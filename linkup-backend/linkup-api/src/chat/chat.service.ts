import {
  Injectable,
  ForbiddenException,
  NotFoundException,
  Inject,
  forwardRef,
} from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { FriendshipStatus, MessageType } from '@prisma/client';
import { FirebaseService } from '../firebase/firebase.service';
import { ChatGateway } from './chat.gateway';

@Injectable()
export class ChatService {
  constructor(
    private prisma: PrismaService,
    private firebaseService: FirebaseService,
    @Inject(forwardRef(() => ChatGateway))
    private chatGateway: ChatGateway,
  ) {}

  // Birebir sohbet odasını bulur veya yoksa katılımcılarıyla birlikte oluşturur
  async getOrCreateDirectConversation(senderId: string, recipientId: string) {
    if (!recipientId || senderId === recipientId) {
      throw new ForbiddenException('Geçersiz hedef kullanıcı.');
    }

    // Blok kontrolü
    const isBlocked = await this.prisma.block.findFirst({
      where: {
        OR: [
          { blockerId: senderId, blockedId: recipientId },
          { blockerId: recipientId, blockedId: senderId },
        ],
      },
    });

    if (isBlocked) {
      throw new ForbiddenException('Engellenen kullanıcıyla mesajlaşılamaz.');
    }

    let conversation: any = await this.prisma.conversation.findFirst({
      where: {
        isGroup: false,
        AND: [
          { participants: { some: { userId: senderId } } },
          { participants: { some: { userId: recipientId } } },
        ],
      },
      include: {
        participants: {
          include: {
            user: {
              select: {
                id: true,
                fullName: true,
                username: true,
                profile: { select: { photoUrl1: true } },
              },
            },
          },
        },
      },
    });

    if (!conversation) {
      conversation = await this.prisma.conversation.create({
        data: {
          isGroup: false,
          participants: {
            create: [{ userId: senderId }, { userId: recipientId }],
          },
        },
        include: {
          participants: {
            include: {
              user: {
                select: {
                  id: true,
                  fullName: true,
                  username: true,
                  profile: { select: { photoUrl1: true } },
                },
              },
            },
          },
        },
      });
    }

    return conversation;
  }

  // Arkadaş olmadan önce yalnızca 1 tanışma mesajı gönderme kontrolü
  private async validateDirectMessageLimit(
    conversationId: string,
    senderId: string,
    recipientId: string,
  ) {
    const areFriends = await this.prisma.friendship.findFirst({
      where: {
        OR: [
          { requesterId: senderId, addresseeId: recipientId, status: FriendshipStatus.ACCEPTED },
          { requesterId: recipientId, addresseeId: senderId, status: FriendshipStatus.ACCEPTED },
        ],
      },
    });

    if (!areFriends) {
      // Karşı taraf bu sohbette daha önce hiç mesaj atmış mı?
      const recipientReplyCount = await this.prisma.message.count({
        where: {
          conversationId,
          senderId: recipientId,
        },
      });

      // Karşı taraf henüz hiç yanıt vermediyse ve gönderen zaten mesaj atmışsa 2. mesajı engelle
      if (recipientReplyCount === 0) {
        const mySentCount = await this.prisma.message.count({
          where: {
            conversationId,
            senderId,
          },
        });

        if (mySentCount >= 1) {
          throw new ForbiddenException(
            'Arkadaş olmadan önce yalnızca 1 tanışma mesajı gönderebilirsiniz. Karşı tarafın yanıt vermesini bekleyin.',
          );
        }
      }
    }
  }

  async sendGroupMessage(
    senderId: string,
    conversationId: string,
    content: string,
    mediaUrl?: string,
    type: MessageType = MessageType.TEXT,
  ) {
    if (!senderId || !conversationId || (!content && !mediaUrl)) {
      throw new ForbiddenException('Eksik mesaj parametreleri.');
    }

    const conversation: any = await this.prisma.conversation.findUnique({
      where: { id: conversationId },
      include: {
        event: { include: { participants: true } },
        participants: true,
      },
    });

    if (!conversation) {
      throw new NotFoundException('Sohbet odası bulunamadı.');
    }

    let isAllowed = conversation.participants.some((p: any) => p.userId === senderId);

    if (!isAllowed && conversation.event) {
      const isHost = conversation.event.hostId === senderId;
      const isEventParticipant = (conversation.event.participants || []).some(
        (p: any) => (p.userId ?? p.user?.id) === senderId,
      );
      if (isHost || isEventParticipant) {
        await this.prisma.conversationParticipant.create({
          data: { conversationId, userId: senderId },
        });
        isAllowed = true;
      }
    }

    if (!isAllowed) {
      throw new ForbiddenException('Bu sohbet odasına mesaj gönderme yetkiniz yok.');
    }

    // Birebir sohbette karşı taraf silinmiş mi ve 1 mesaj hakkı kuralı
    if (!conversation.isGroup) {
      const recipient = conversation.participants.find((p: any) => p.userId !== senderId);
      if (!recipient) {
        throw new ForbiddenException('Bu kullanıcı hesabını sildiği için mesaj gönderilemez.');
      }
      await this.validateDirectMessageLimit(conversationId, senderId, recipient.userId);
    }

    const message: any = await this.prisma.message.create({
      data: {
        conversationId,
        senderId,
        content: content || '',
        mediaUrl: mediaUrl || null,
        type: type,
      },
      include: {
        sender: {
          select: {
            id: true,
            fullName: true,
            username: true,
            profile: { select: { photoUrl1: true } },
          },
        },
      },
    });

    await this.prisma.conversation.update({
      where: { id: conversationId },
      data: { updatedAt: new Date() },
    });

    // --- ANLIK WEBSOCKET YAYINI ---
    try {
      const gatewayServer = (this.chatGateway as any)?.server;
      if (gatewayServer) {
        gatewayServer.to(`conv:${conversationId}`).emit('new_message', message);
        for (const p of conversation.participants) {
          gatewayServer.to(`user:${p.userId}`).emit('new_message', message);
        }
      }
    } catch (wsErr) {
      console.error('[WebSocket] Anlık iletim hatası:', wsErr);
    }

    // --- BİLDİRİM GÖNDERİMİ ---
    try {
      const otherParticipants = (conversation.participants || []).filter((p: any) => p.userId !== senderId);

      for (const p of otherParticipants) {
        const user: any = await this.prisma.user.findUnique({
          where: { id: p.userId },
          select: { fcmToken: true } as any,
        });

        if (user?.fcmToken && message.sender?.fullName) {
          await this.firebaseService.sendNotification(
            user.fcmToken,
            message.sender.fullName,
            content.length > 50 ? content.substring(0, 50) + '...' : content,
          );
        }
      }
    } catch (error) {
      console.error('[Bildirim Radarı] Hata oluştu:', error);
    }

    return message;
  }

  async sendDirectMessage(
    senderId: string,
    recipientId: string,
    content: string,
    mediaUrl?: string,
    type: MessageType = MessageType.TEXT,
  ) {
    if (!recipientId) {
      throw new ForbiddenException('Hedef kullanıcı ID belirtilmedi.');
    }

    if (senderId === recipientId) {
      throw new ForbiddenException('Kendinize mesaj gönderemezsiniz.');
    }

    const conversation = await this.getOrCreateDirectConversation(senderId, recipientId);

    // 1 Mesaj sınır kontrolü
    await this.validateDirectMessageLimit(conversation.id, senderId, recipientId);

    const message: any = await this.prisma.message.create({
      data: {
        conversationId: conversation.id,
        senderId,
        content: content || '',
        mediaUrl: mediaUrl || null,
        type: type,
      },
      include: {
        sender: {
          select: {
            id: true,
            fullName: true,
            username: true,
            profile: { select: { photoUrl1: true } },
          },
        },
      },
    });

    await this.prisma.conversation.update({
      where: { id: conversation.id },
      data: { updatedAt: new Date() },
    });

    // --- ANLIK WEBSOCKET YAYINI ---
    try {
      const gatewayServer = (this.chatGateway as any)?.server;
      if (gatewayServer) {
        gatewayServer.to(`conv:${conversation.id}`).emit('new_message', message);
        gatewayServer.to(`user:${recipientId}`).emit('new_message', message);
        gatewayServer.to(`user:${senderId}`).emit('new_message', message);
      }
    } catch (wsErr) {
      console.error('[WebSocket] Anlık DM iletim hatası:', wsErr);
    }

    // --- BİLDİRİM GÖNDERİMİ ---
    try {
      const recipient: any = await this.prisma.user.findUnique({
        where: { id: recipientId },
        select: { fcmToken: true } as any,
      });

      if (recipient?.fcmToken && message.sender?.fullName) {
        await this.firebaseService.sendNotification(
          recipient.fcmToken,
          message.sender.fullName,
          content.length > 50 ? content.substring(0, 50) + '...' : content,
        );
      }
    } catch (error) {
      console.error('[Bildirim Radarı] Hata oluştu:', error);
    }

    return { message, conversation };
  }

  async markAsRead(userId: string, conversationId: string) {
    await this.prisma.message.updateMany({
      where: {
        conversationId,
        senderId: { not: userId },
        isRead: false,
      },
      data: { isRead: true },
    });

    return { success: true, conversationId };
  }

  async getConversationMessages(userId: string, conversationId: string) {
    const conversation: any = await this.prisma.conversation.findUnique({
      where: { id: conversationId },
      include: {
        event: { include: { participants: true } },
        participants: true,
      },
    });

    if (!conversation) {
      throw new NotFoundException('Sohbet odası bulunamadı.');
    }

    let isAllowed = conversation.participants.some((p: any) => p.userId === userId);

    if (!isAllowed && conversation.event) {
      const isHost = conversation.event.hostId === userId;
      const isEventParticipant = (conversation.event.participants || []).some(
        (p: any) => (p.userId ?? p.user?.id) === userId,
      );
      if (isHost || isEventParticipant) {
        await this.prisma.conversationParticipant.create({
          data: { conversationId, userId },
        });
        isAllowed = true;
      }
    }

    if (!isAllowed) {
      throw new ForbiddenException('Bu sohbete erişim yetkiniz yok.');
    }

    return this.prisma.message.findMany({
      where: { conversationId },
      include: {
        sender: {
          select: {
            id: true,
            fullName: true,
            username: true,
            profile: { select: { photoUrl1: true } },
          },
        },
      },
      orderBy: { createdAt: 'asc' },
    });
  }

  async getMyConversations(userId: string) {
    const conversations = await this.prisma.conversation.findMany({
      where: {
        OR: [
          {
            isGroup: false,
            participants: { some: { userId } },
          },
          {
            isGroup: true,
            event: {
              isActive: true,
              hostId: userId,
            },
          },
          {
            isGroup: true,
            event: {
              isActive: true,
              participants: { some: { userId } },
            },
          },
          {
            isGroup: true,
            participants: { some: { userId } },
            event: {
              isActive: true,
            },
          },
        ],
      },
      include: {
        event: { select: { id: true, title: true, category: true, isActive: true } },
        participants: {
          include: {
            user: {
              select: {
                id: true,
                fullName: true,
                username: true,
                profile: { select: { photoUrl1: true } },
              },
            },
          },
        },
        messages: {
          orderBy: { createdAt: 'desc' },
          take: 1,
        },
      },
      orderBy: { updatedAt: 'desc' },
    });

    const results = await Promise.all(
      conversations.map(async (conv: any) => {
        const unreadCount = await this.prisma.message.count({
          where: {
            conversationId: conv.id,
            senderId: { not: userId },
            isRead: false,
          },
        });

        // Birebir sohbette karşı tarafı ve hesap silinme durumunu belirleme
        let otherUser = null;
        let isDeletedAccount = false;

        if (!conv.isGroup) {
          const otherParticipant = conv.participants.find((p: any) => p.userId !== userId);
          if (otherParticipant?.user) {
            otherUser = otherParticipant.user;
          } else {
            // Karşı taraf hesabını silmiş
            isDeletedAccount = true;
            otherUser = {
              id: null,
              fullName: 'Silinmiş Hesap',
              username: 'deleted_user',
              profile: { photoUrl1: null },
            };
          }
        }

        return {
          ...conv,
          otherUser,
          isDeletedAccount,
          unreadCount,
        };
      }),
    );

    return results;
  }

  // Sohbeti Silme Metodu
  async deleteConversation(userId: string, conversationId: string) {
    const conversation: any = await this.prisma.conversation.findUnique({
      where: { id: conversationId },
      include: { participants: true },
    });

    if (!conversation) {
      throw new NotFoundException('Sohbet odası bulunamadı.');
    }

    const isParticipant = conversation.participants.some((p: any) => p.userId === userId);
    if (!isParticipant) {
      throw new ForbiddenException('Bu sohbeti silme yetkiniz yok.');
    }

    if (!conversation.isGroup) {
      // Birebir sohbeti ve bağlı kayıtları temizle
      await this.prisma.message.deleteMany({
        where: { conversationId },
      });

      await this.prisma.conversationParticipant.deleteMany({
        where: { conversationId },
      });

      await this.prisma.conversation.delete({
        where: { id: conversationId },
      });
    } else {
      // Grup sohbetinde kullanıcıyı odadan çıkar
      await this.prisma.conversationParticipant.deleteMany({
        where: {
          conversationId,
          userId,
        },
      });
    }

    return { success: true, conversationId };
  }
}
