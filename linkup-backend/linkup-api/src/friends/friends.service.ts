import { Injectable, BadRequestException, NotFoundException, ConflictException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { FriendshipStatus } from '@prisma/client';
import { FirebaseService } from '../firebase/firebase.service';

@Injectable()
export class FriendsService {
  constructor(
    private prisma: PrismaService,
    private firebaseService: FirebaseService,
  ) {}

  async sendRequest(userId: string, targetUserId: string) {
    if (userId === targetUserId) {
      throw new BadRequestException('Kendinize arkadaşlık isteği gönderemezsiniz.');
    }

    const targetUser = await this.prisma.user.findUnique({
      where: { id: targetUserId },
      select: { id: true, fcmToken: true, isBanned: true },
    });

    if (!targetUser || targetUser.isBanned) {
      throw new NotFoundException('Kullanıcı bulunamadı.');
    }

    const existing = await this.prisma.friendship.findFirst({
      where: {
        OR: [
          { requesterId: userId, addresseeId: targetUserId },
          { requesterId: targetUserId, addresseeId: userId },
        ],
      },
    });

    let friendshipRecord: any;

    if (existing) {
      if (existing.status === FriendshipStatus.ACCEPTED) {
        throw new ConflictException('Zaten arkadaşsınız.');
      }
      if (existing.status === FriendshipStatus.PENDING) {
        throw new ConflictException('Zaten bekleyen bir arkadaşlık isteği mevcut.');
      }
      friendshipRecord = await this.prisma.friendship.update({
        where: { id: existing.id },
        data: {
          requesterId: userId,
          addresseeId: targetUserId,
          status: FriendshipStatus.PENDING,
        },
      });
    } else {
      friendshipRecord = await this.prisma.friendship.create({
        data: {
          requesterId: userId,
          addresseeId: targetUserId,
          status: FriendshipStatus.PENDING,
        },
      });
    }

    // --- YENİ ARKADAŞLIK İSTEĞİ BİLDİRİMİ ---
    try {
      const sender = await this.prisma.user.findUnique({
        where: { id: userId },
        select: { fullName: true },
      });

      const token = targetUser.fcmToken;
      const senderName = sender?.fullName;

      if (token && senderName) {
        await this.firebaseService.sendNotification(
          token as string,
          'Yeni Arkadaşlık İsteği',
          `${senderName} sana bir arkadaşlık isteği gönderdi.`,
        );
      }
    } catch (error) {
      console.error('[FriendsService] Arkadaşlık isteği bildirimi gönderilemedi:', error);
    }

    return friendshipRecord;
  }

  async cancelRequest(userId: string, targetUserId: string) {
    const request = await this.prisma.friendship.findFirst({
      where: {
        status: FriendshipStatus.PENDING,
        OR: [
          { requesterId: userId, addresseeId: targetUserId },
          { requesterId: targetUserId, addresseeId: userId },
        ],
      },
    });

    if (!request) {
      throw new NotFoundException('İptal edilecek bekleyen bir istek bulunamadı.');
    }

    await this.prisma.friendship.delete({
      where: { id: request.id },
    });

    return { message: 'Arkadaşlık isteği iptal edildi.' };
  }

  async respondToRequest(userId: string, requestId: string, action: 'ACCEPT' | 'REJECT') {
    const request = await this.prisma.friendship.findUnique({
      where: { id: requestId },
    });

    if (!request || request.addresseeId !== userId) {
      throw new NotFoundException('Arkadaşlık isteği bulunamadı veya yetkiniz yok.');
    }

    if (request.status !== FriendshipStatus.PENDING) {
      throw new BadRequestException('Bu istek daha önce yanıtlanmış.');
    }

    if (action === 'ACCEPT') {
      const updated = await this.prisma.friendship.update({
        where: { id: requestId },
        data: { status: FriendshipStatus.ACCEPTED },
      });

      await this.prisma.profile.updateMany({
        where: { userId: { in: [request.requesterId, request.addresseeId] } },
        data: { friendsCount: { increment: 1 } },
      });

      // --- İSTEK KABUL EDİLDİ BİLDİRİMİ ---
            // --- İSTEK KABUL EDİLDİ BİLDİRİMİ ---
      try {
        const accepter: any = await this.prisma.user.findUnique({
          where: { id: userId },
          select: { fullName: true },
        });

        const requester: any = await this.prisma.user.findUnique({
          where: { id: request.requesterId },
          select: { fcmToken: true } as any,
        });

        const requesterToken = requester?.fcmToken;
        const accepterName = accepter?.fullName;

        if (requesterToken && accepterName) {
          await this.firebaseService.sendNotification(
            requesterToken,
            'İstek Kabul Edildi',
            `${accepterName} arkadaşlık isteğini kabul etti.`,
          );
        }
      } catch (error) {
        console.error('[FriendsService] İstek kabul bildirimi gönderilemedi:', error);
      }


      return updated;
    } else {
      return this.prisma.friendship.delete({
        where: { id: requestId },
      });
    }
  }

  async getPendingRequests(userId: string) {
    return this.prisma.friendship.findMany({
      where: {
        addresseeId: userId,
        status: FriendshipStatus.PENDING,
      },
      include: {
        requester: {
          select: {
            id: true,
            fullName: true,
            username: true,
            profile: {
              select: { photoUrl1: true, bio: true, averageRating: true },
            },
          },
        },
      },
      orderBy: { createdAt: 'desc' },
    });
  }

  async getMyFriends(userId: string) {
    const friendships: any[] = await this.prisma.friendship.findMany({
      where: {
        status: FriendshipStatus.ACCEPTED,
        OR: [{ requesterId: userId }, { addresseeId: userId }],
      },
      include: {
        requester: {
          select: {
            id: true,
            fullName: true,
            username: true,
            profile: { select: { photoUrl1: true } },
          },
        },
        addressee: {
          select: {
            id: true,
            fullName: true,
            username: true,
            profile: { select: { photoUrl1: true } },
          },
        },
      },
    });

    return friendships.map((f: any) => (f.requesterId === userId ? f.addressee : f.requester));
  }

  async removeFriend(userId: string, targetUserId: string) {
    const friendship = await this.prisma.friendship.findFirst({
      where: {
        status: FriendshipStatus.ACCEPTED,
        OR: [
          { requesterId: userId, addresseeId: targetUserId },
          { requesterId: targetUserId, addresseeId: userId },
        ],
      },
    });

    if (!friendship) {
      throw new NotFoundException('Arkadaşlık ilişkisi bulunamadı.');
    }

    await this.prisma.friendship.delete({
      where: { id: friendship.id },
    });

    await this.prisma.profile.updateMany({
      where: { userId: { in: [userId, targetUserId] } },
      data: { friendsCount: { decrement: 1 } },
    });

    return { message: 'Arkadaşlıktan çıkarıldı.' };
  }
}
