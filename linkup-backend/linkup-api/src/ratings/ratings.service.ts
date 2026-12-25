import { Injectable, BadRequestException, ForbiddenException, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { RateUserDto } from './dto/rate-user.dto';

@Injectable()
export class RatingsService {
  constructor(private prisma: PrismaService) {}

  async submitRating(raterId: string, dto: RateUserDto) {
    const { targetUserId, score, privateFeedback, eventId } = dto;

    if (raterId === targetUserId) {
      throw new BadRequestException('Kendinize puan veremezsiniz.');
    }

    const targetUser = await this.prisma.user.findUnique({
      where: { id: targetUserId },
      include: { profile: true },
    });

    if (!targetUser) {
      throw new NotFoundException('Kullanıcı bulunamadı.');
    }

    // Ortak etkinlik geçmişi kontrolü:
    // 1) raterId host iken targetUserId katılımcı mı?
    // 2) targetUserId host iken raterId katılımcı mı?
    // 3) İkisi de aynı etkinlikte katılımcı mı?
    const sharedAsHostOrGuest = await this.prisma.event.findFirst({
      where: {
        OR: [
          {
            hostId: raterId,
            participants: { some: { userId: targetUserId } },
          },
          {
            hostId: targetUserId,
            participants: { some: { userId: raterId } },
          },
        ],
      },
    });

    let hasSharedEvent = !!sharedAsHostOrGuest;

    if (!hasSharedEvent) {
      const coParticipant = await this.prisma.eventParticipant.findFirst({
        where: {
          userId: raterId,
          event: {
            participants: { some: { userId: targetUserId } },
          },
        },
      });
      hasSharedEvent = !!coParticipant;
    }

    if (!hasSharedEvent) {
      throw new ForbiddenException(
        'Yalnızca daha önce birlikte aynı etkinliğe katıldığınız kişileri puanlayabilirsiniz.',
      );
    }

    // Önceki bir puanlama var mı kontrol et, varsa güncelle yoksa oluştur
    const existing = await this.prisma.eventRating.findFirst({
      where: {
        raterId,
        ratedId: targetUserId,
      },
    });

    let ratingRecord;
    if (existing) {
      ratingRecord = await this.prisma.eventRating.update({
        where: { id: existing.id },
        data: {
          score,
          privateFeedback: privateFeedback || null,
          eventId: eventId || existing.eventId,
        },
      });
    } else {
      ratingRecord = await this.prisma.eventRating.create({
        data: {
          raterId,
          ratedId: targetUserId,
          score,
          privateFeedback: privateFeedback || null,
          eventId: eventId || null,
        },
      });
    }

    // Kullanıcının güncel ortalama puanını hesapla
    const allRatings = await this.prisma.eventRating.findMany({
      where: { ratedId: targetUserId },
      select: { score: true },
    });

    const totalRatings = allRatings.length;
    const sum = allRatings.reduce((acc: number, curr: { score: number }) => acc + curr.score, 0);
    const avgScore = Number((sum / totalRatings).toFixed(1));

    await this.prisma.profile.update({
      where: { userId: targetUserId },
      data: {
        averageRating: avgScore,
        totalRatings,
      },
    });

    return {
      message: 'Değerlendirmeniz başarıyla kaydedildi.',
      rating: ratingRecord,
    };
  }
}
