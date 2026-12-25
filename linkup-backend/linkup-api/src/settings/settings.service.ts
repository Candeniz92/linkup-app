import { Injectable, ForbiddenException, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { MembershipTier, FriendshipStatus } from '@prisma/client';

@Injectable()
export class SettingsService {
  constructor(private prisma: PrismaService) {}

  async updatePrivacySettings(
    userId: string,
    userTier: MembershipTier,
    body: {
      hideOnlineStatus?: boolean;
      hideDistance?: boolean;
      simulatedLatitude?: number;
      simulatedLongitude?: number;
    },
  ) {
    if (userTier !== MembershipTier.PRO) {
      if (
        body.hideOnlineStatus ||
        body.hideDistance ||
        body.simulatedLatitude ||
        body.simulatedLongitude
      ) {
        throw new ForbiddenException(
          'Bu gizlilik ve sahte konum ayarlari sadece Pro uyeler icindir.',
        );
      }
    }

    return this.prisma.userSetting.update({
      where: { userId },
      data: body,
    });
  }

  async deleteAccount(userId: string) {
    const user = await this.prisma.user.findUnique({
      where: { id: userId },
    });

    if (!user) {
      throw new NotFoundException('Kullanıcı bulunamadı.');
    }

    await this.prisma.$transaction(async (tx) => {
      // 1. Onaylı arkadaşlarını bul ve onların friendsCount sayacını 1 azalt
      const acceptedFriendships = await tx.friendship.findMany({
        where: {
          status: FriendshipStatus.ACCEPTED,
          OR: [{ requesterId: userId }, { addresseeId: userId }],
        },
      });

      const partnerIds = acceptedFriendships.map((f) =>
        f.requesterId === userId ? f.addresseeId : f.requesterId,
      );

      if (partnerIds.length > 0) {
        await tx.profile.updateMany({
          where: { userId: { in: partnerIds } },
          data: { friendsCount: { decrement: 1 } },
        });
      }

      // 2. Arkadaşlık ve istek kayıtlarını tamamen sil
      await tx.friendship.deleteMany({
        where: {
          OR: [{ requesterId: userId }, { addresseeId: userId }],
        },
      });

      // 3. Kullanıcının ev sahibi olduğu etkinlikleri bul ve temizle
      const hostedEvents = await tx.event.findMany({
        where: { hostId: userId },
        include: { conversation: true },
      });

      for (const ev of hostedEvents) {
        if (ev.conversation) {
          // Bu sohbetin mesajlarını ve katılımcılarını temizle
          await tx.message.deleteMany({
            where: { conversationId: ev.conversation.id },
          });
          await tx.conversationParticipant.deleteMany({
            where: { conversationId: ev.conversation.id },
          });
          await tx.conversation.delete({
            where: { id: ev.conversation.id },
          });
        }
        await tx.eventParticipant.deleteMany({
          where: { eventId: ev.id },
        });
        await tx.event.delete({
          where: { id: ev.id },
        });
      }

      // 4. Başka kullanıcıların etkinliklerindeki katılımlarını sil
      await tx.eventParticipant.deleteMany({
        where: { userId },
      });

      // 5. Dahil olduğu tüm sohbet katılımlarını sil
      await tx.conversationParticipant.deleteMany({
        where: { userId },
      });

      // 6. Engelleme (Block) kayıtlarını çift yönlü sil
      await tx.block.deleteMany({
        where: {
          OR: [{ blockerId: userId }, { blockedId: userId }],
        },
      });

      // 7. Şikayet kayıtlarını temizle
      await tx.report.deleteMany({
        where: {
          OR: [{ reporterId: userId }, { reportedId: userId }],
        },
      });

      // 8. Son olarak kullanıcıyı sil (Profile, UserSetting cascade ile otomatik silinir)
      await tx.user.delete({
        where: { id: userId },
      });
    });

    return {
      success: true,
      message: 'Hesabınız ve tüm bağlantılı verileriniz kalıcı olarak silindi.',
    };
  }
}
