import { Injectable, BadRequestException, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { ReportUserDto } from './dto/report-user.dto';
import { FriendshipStatus } from '@prisma/client';

@Injectable()
export class ModerationService {
  constructor(private prisma: PrismaService) {}

  // 1. Kullanıcıyı Engelle ve İlişkileri Sıfırla
  async blockUser(blockerId: string, blockedId: string) {
    if (blockerId === blockedId) {
      throw new BadRequestException('Kendinizi engelleyemezsiniz.');
    }

    const targetUser = await this.prisma.user.findUnique({
      where: { id: blockedId },
    });

    if (!targetUser) {
      throw new NotFoundException('Engellenmek istenen kullanıcı bulunamadı.');
    }

    return await this.prisma.$transaction(async (tx) => {
      // 1. Engelleme kaydını oluştur
      await tx.block.upsert({
        where: {
          blockerId_blockedId: { blockerId, blockedId },
        },
        create: {
          blockerId,
          blockedId,
        },
        update: {},
      });

      // 2. Mevcut arkadaşlık ve beklemedeki istekleri tespit et
      const existingFriendships = await tx.friendship.findMany({
        where: {
          OR: [
            { requesterId: blockerId, addresseeId: blockedId },
            { requesterId: blockedId, addresseeId: blockerId },
          ],
        },
      });

      const hadAcceptedFriendship = existingFriendships.some(
        (f) => f.status === FriendshipStatus.ACCEPTED,
      );

      // Arkadaşlık veya istek kayıtlarını tamamen sil
      if (existingFriendships.length > 0) {
        await tx.friendship.deleteMany({
          where: {
            OR: [
              { requesterId: blockerId, addresseeId: blockedId },
              { requesterId: blockedId, addresseeId: blockerId },
            ],
          },
        });

        // Eğer daha önce onaylı arkadaşlarsa profillerdeki friendsCount sayacını 1 düşür
        if (hadAcceptedFriendship) {
          await tx.profile.updateMany({
            where: { userId: { in: [blockerId, blockedId] } },
            data: { friendsCount: { decrement: 1 } },
          });
        }
      }

      // 3. Engelleyenin ev sahibi olduğu etkinlikleri bul
      const myHostedEvents = await tx.event.findMany({
        where: { hostId: blockerId },
        include: { conversation: true },
      });

      const myEventIds = myHostedEvents.map((e) => e.id);
      const myConvIds = myHostedEvents
        .map((e) => e.conversation?.id)
        .filter((id): id is string => Boolean(id));

      if (myEventIds.length > 0) {
        // Engellenen kullanıcının bu etkinliklerdeki kayıtlarını bul
        const affectedParticipations = await tx.eventParticipant.findMany({
          where: {
            eventId: { in: myEventIds },
            userId: blockedId,
          },
        });

        if (affectedParticipations.length > 0) {
          // Etkinlik katılımcılarından çıkar
          await tx.eventParticipant.deleteMany({
            where: {
              eventId: { in: myEventIds },
              userId: blockedId,
            },
          });

          // Etkinliğin grup sohbetinden çıkar
          if (myConvIds.length > 0) {
            await tx.conversationParticipant.deleteMany({
              where: {
                conversationId: { in: myConvIds },
                userId: blockedId,
              },
            });
          }

          // Engellenen kullanıcının katıldığı etkinlik sayısını (eventsAttended) düşür
          await tx.profile.update({
            where: { userId: blockedId },
            data: {
              eventsAttended: {
                decrement: affectedParticipations.length,
              },
            },
          });
        }
      }

      return {
        message: 'Kullanıcı başarıyla engellendi, arkadaşlık bağı ve etkinlik katılımları kaldırıldı.',
      };
    });
  }

  // 2. Engeli Kaldır
  async unblockUser(blockerId: string, blockedId: string) {
    const blockRecord = await this.prisma.block.findUnique({
      where: {
        blockerId_blockedId: { blockerId, blockedId },
      },
    });

    if (!blockRecord) {
      throw new NotFoundException('Bu kullanıcı engellenmişler listenizde yok.');
    }

    await this.prisma.block.delete({
      where: {
        blockerId_blockedId: { blockerId, blockedId },
      },
    });

    return { message: 'Engelleme kaldırıldı.' };
  }

  // 3. Engellenenler Listesi
  async getBlockedUsers(userId: string) {
    const blocks = await this.prisma.block.findMany({
      where: { blockerId: userId },
      include: {
        blocked: {
          select: {
            id: true,
            fullName: true,
            username: true,
            profile: {
              select: {
                photoUrl1: true,
              },
            },
          },
        },
      },
      orderBy: { createdAt: 'desc' },
    });

    return blocks.map((b) => ({
      blockId: b.id,
      blockedId: b.blocked.id,
      fullName: b.blocked.fullName,
      username: b.blocked.username,
      photoUrl: b.blocked.profile?.photoUrl1 || null,
      blockedAt: b.createdAt,
    }));
  }

  // 4. Kullanıcıyı Şikayet Et
  async reportUser(reporterId: string, dto: ReportUserDto) {
    if (reporterId === dto.reportedId) {
      throw new BadRequestException('Kendinizi şikayet edemezsiniz.');
    }

    const targetUser = await this.prisma.user.findUnique({
      where: { id: dto.reportedId },
    });

    if (!targetUser) {
      throw new NotFoundException('Şikayet edilecek kullanıcı bulunamadı.');
    }

    const report = await this.prisma.report.create({
      data: {
        reporterId,
        reportedId: dto.reportedId,
        reason: dto.reason,
      },
    });

    return {
      message: 'Şikayetiniz moderasyon ekibine iletildi. İnceleme başlatılmıştır.',
      reportId: report.id,
    };
  }
}
