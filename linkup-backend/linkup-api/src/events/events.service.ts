import {
  Injectable,
  BadRequestException,
  NotFoundException,
  ForbiddenException,
  Inject,
  forwardRef,
} from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { CreateEventDto } from './dto/create-event.dto';
import { GetNearbyEventsDto } from './dto/get-nearby-events.dto';
import { MembershipTier } from '@prisma/client';
import { Cron, CronExpression } from '@nestjs/schedule';
import { FirebaseService } from '../firebase/firebase.service';
import { ChatGateway } from '../chat/chat.gateway';

@Injectable()
export class EventsService {
  constructor(
    private prisma: PrismaService,
    private firebaseService: FirebaseService,
    @Inject(forwardRef(() => ChatGateway))
    private chatGateway: ChatGateway,
  ) {}

  private calculateDistance(lat1: number, lon1: number, lat2: number, lon2: number): number {
    const R = 6371; // km
    const dLat = (lat2 - lat1) * (Math.PI / 180);
    const dLon = (lon2 - lon1) * (Math.PI / 180);
    const a =
      Math.sin(dLat / 2) * Math.sin(dLat / 2) +
      Math.cos(lat1 * (Math.PI / 180)) *
        Math.cos(lat2 * (Math.PI / 180)) *
        Math.sin(dLon / 2) *
        Math.sin(dLon / 2);
    const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
    return Number((R * c).toFixed(1));
  }

  async createEvent(userId: string, dto: CreateEventDto) {
    const eventTime = new Date(dto.eventDate);
    if (eventTime <= new Date()) {
      throw new BadRequestException('Etkinlik tarihi gelecekte bir zaman olmalidir.');
    }

    const event = await this.prisma.event.create({
      data: {
        hostId: userId,
        title: dto.title,
        description: dto.description,
        category: dto.category,
        eventDate: eventTime,
        maxGuests: dto.maxGuests,
        latitude: dto.latitude,
        longitude: dto.longitude,
        participants: {
          create: {
            userId: userId,
          },
        },
        conversation: {
          create: {
            isGroup: true,
            participants: {
              create: {
                userId: userId,
              },
            },
          },
        },
      },
      include: {
        conversation: true,
      },
    });

    await this.prisma.profile.update({
      where: { userId },
      data: { eventsHosted: { increment: 1 } },
    });

    return {
      message: 'Etkinlik basariyla olusturuldu.',
      eventId: event.id,
      conversationId: event.conversation?.id,
    };
  }

  async getNearbyEvents(user: { id: string; tier: MembershipTier }, query: GetNearbyEventsDto) {
    const page = query.page && query.page > 0 ? query.page : 1;
    const limit = query.limit && query.limit > 0 ? Math.min(query.limit, 50) : 20;
    const skip = (page - 1) * limit;

    const blocks = await this.prisma.block.findMany({
      where: {
        OR: [
          { blockerId: user.id },
          { blockedId: user.id },
        ],
      },
      select: { blockerId: true, blockedId: true },
    });

    const excludedHostIds = new Set<string>();
    blocks.forEach((b) => {
      if (b.blockerId === user.id) excludedHostIds.add(b.blockedId);
      if (b.blockedId === user.id) excludedHostIds.add(b.blockerId);
    });
    excludedHostIds.delete(user.id);

    const now = new Date();
    let dateFilter: any = { gte: now };

    if (query.timeFilter === 'TODAY') {
      const endOfToday = new Date(now);
      endOfToday.setHours(23, 59, 59, 999);
      dateFilter = { gte: now, lte: endOfToday };
    } else if (query.timeFilter === 'THIS_WEEK') {
      const endOfWeek = new Date(now);
      const day = now.getDay();
      const diffToSunday = day === 0 ? 0 : 7 - day;
      endOfWeek.setDate(now.getDate() + diffToSunday);
      endOfWeek.setHours(23, 59, 59, 999);
      dateFilter = { gte: now, lte: endOfWeek };
    }

    const isPro = user.tier === MembershipTier.PRO;

    // FREE üyeler için 50 km Bounding Box; PRO üyeler için coğrafi filtre kaldırılır
    let locationWhereClause: any = {};
    if (!isPro) {
      const searchRadiusKm = 50;
      const latDelta = searchRadiusKm / 111.0;
      const safeCos = Math.max(0.01, Math.cos((query.lat * Math.PI) / 180));
      const lngDelta = searchRadiusKm / (111.0 * safeCos);

      locationWhereClause = {
        latitude: {
          gte: query.lat - latDelta,
          lte: query.lat + latDelta,
        },
        longitude: {
          gte: query.lng - lngDelta,
          lte: query.lng + lngDelta,
        },
      };
    }

    const events = await this.prisma.event.findMany({
      where: {
        isActive: true,
        isCompleted: false,
        eventDate: dateFilter,
        ...locationWhereClause,
        ...(query.category ? { category: query.category } : {}),
        ...(excludedHostIds.size > 0 ? { hostId: { notIn: Array.from(excludedHostIds) } } : {}),
        ...(query.search
          ? {
              OR: [
                { title: { contains: query.search, mode: 'insensitive' } },
                { description: { contains: query.search, mode: 'insensitive' } },
              ],
            }
          : {}),
      },
      select: {
        id: true,
        title: true,
        description: true,
        category: true,
        eventDate: true,
        latitude: true,
        longitude: true,
        maxGuests: true,
        conversation: { select: { id: true } },
        participants: { select: { userId: true } },
        host: {
          select: {
            id: true,
            fullName: true,
            username: true,
            profile: {
              select: {
                photoUrl1: true,
                photoUrl2: true,
                bio: true,
                averageRating: true,
              },
            },
          },
        },
      },
      orderBy: { eventDate: 'asc' },
    });

    let formattedEvents = events.map((event) => {
      const distance = this.calculateDistance(query.lat, query.lng, event.latitude, event.longitude);
      const isNearby = distance <= 25.0;
      const canJoin = isPro || isNearby;
      const isHost = event.host?.id === user.id;
      const isJoined = event.participants?.some((p: any) => p.userId === user.id) ?? false;

      return {
        id: event.id,
        title: event.title,
        description: event.description,
        category: event.category,
        eventDate: event.eventDate,
        latitude: event.latitude,
        longitude: event.longitude,
        maxGuests: event.maxGuests,
        currentGuests: event.participants?.length ?? 0,
        distanceText: `${distance} km uzaklikta`,
        distanceKm: distance,
        canJoin,
        isHost,
        isJoined,
        conversationId: event.conversation?.id,
        host: {
          id: event.host?.id,
          fullName: event.host?.fullName,
          username: event.host?.username,
          rating: event.host?.profile?.averageRating ?? 10.0,
          photoUrl: event.host?.profile?.photoUrl1 ?? null,
          photoUrl1: event.host?.profile?.photoUrl1 ?? null,
          photoUrl2: event.host?.profile?.photoUrl2 ?? null,
          bio: event.host?.profile?.bio ?? '',
        },
      };
    });

    if (query.sortBy === 'DATE') {
      formattedEvents.sort((a, b) => new Date(a.eventDate).getTime() - new Date(b.eventDate).getTime());
    } else if (query.sortBy === 'POPULAR') {
      formattedEvents.sort((a, b) => b.currentGuests - a.currentGuests);
    } else {
      formattedEvents.sort((a, b) => a.distanceKm - b.distanceKm);
    }

    return formattedEvents.slice(skip, skip + limit);
  }

  async joinEvent(userId: string, userTier: MembershipTier, eventId: string, userCoords?: { lat: number; lng: number }) {
    const event = await this.prisma.event.findUnique({
      where: { id: eventId },
      include: {
        participants: true,
        conversation: true,
      },
    });

    if (!event || !event.isActive) {
      throw new NotFoundException('Etkinlik bulunamadi veya sonlandirilmis.');
    }

    if (event.participants.some((p) => p.userId === userId)) {
      throw new BadRequestException('Bu etkinlige zaten katildiniz.');
    }

    if (event.participants.length >= event.maxGuests) {
      throw new BadRequestException('Etkinlik kontenjani dolmustur.');
    }

    if (userTier === MembershipTier.FREE && userCoords) {
      const distance = this.calculateDistance(userCoords.lat, userCoords.lng, event.latitude, event.longitude);
      if (distance > 25.0) {
        throw new ForbiddenException('25 km den uzak etkinliklere katilabilmek icin Pro uyelik gereklidir.');
      }
    }

    await this.prisma.$transaction([
      this.prisma.eventParticipant.create({
        data: {
          eventId,
          userId,
        },
      }),
      this.prisma.conversationParticipant.create({
        data: {
          conversationId: event.conversation!.id,
          userId,
        },
      }),
      this.prisma.profile.update({
        where: { userId },
        data: { eventsAttended: { increment: 1 } },
      }),
    ]);

    return { message: 'Etkinlige basariyla katildiniz.', conversationId: event.conversation?.id };
  }

  async deleteEvent(userId: string, eventId: string) {
    const event = await this.prisma.event.findUnique({
      where: { id: eventId },
      include: { conversation: true },
    });

    if (!event) {
      throw new NotFoundException('Etkinlik bulunamadi.');
    }

    if (event.hostId !== userId) {
      throw new ForbiddenException('Sadece kendi olusturdugunuz etkinlikleri silebilirsiniz.');
    }

    const conversationId = event.conversation?.id;

    await this.prisma.$transaction(async (tx) => {
      await tx.event.delete({
        where: { id: eventId },
      });

      await tx.profile.update({
        where: { userId },
        data: { eventsHosted: { decrement: 1 } },
      });
    });

    if (conversationId && this.chatGateway?.server) {
      this.chatGateway.server.to(`conv:${conversationId}`).emit('event_deleted', {
        eventId,
        conversationId,
        message: 'Bu etkinlik organizatör tarafından iptal edildi ve silindi.',
      });
    }

    return { message: 'Etkinlik basariyla silindi.' };
  }

  async getEventParticipants(eventId: string) {
    const participants: any[] = await this.prisma.eventParticipant.findMany({
      where: { eventId },
      select: {
        joinedAt: true,
        user: {
          select: {
            id: true,
            fullName: true,
            username: true,
            profile: {
              select: {
                photoUrl1: true,
                photoUrl2: true,
                averageRating: true,
                bio: true,
              },
            },
          },
        },
      },
      orderBy: { joinedAt: 'asc' },
    });

    return participants.map((p) => ({
      userId: p.user?.id,
      fullName: p.user?.fullName,
      username: p.user?.username,
      photoUrl: p.user?.profile?.photoUrl1 ?? null,
      photoUrl1: p.user?.profile?.photoUrl1 ?? null,
      photoUrl2: p.user?.profile?.photoUrl2 ?? null,
      rating: p.user?.profile?.averageRating ?? 10.0,
      bio: p.user?.profile?.bio ?? '',
      joinedAt: p.joinedAt,
    }));
  }

  async removeParticipant(hostUserId: string, eventId: string, targetUserId: string) {
    const event = await this.prisma.event.findUnique({
      where: { id: eventId },
      include: {
        participants: true,
        conversation: true,
      },
    });

    if (!event) {
      throw new NotFoundException('Etkinlik bulunamadı.');
    }

    if (event.hostId !== hostUserId) {
      throw new ForbiddenException('Yalnızca etkinlik sahibi katılımcıları çıkarabilir.');
    }

    if (event.hostId === targetUserId) {
      throw new BadRequestException('Etkinlik sahibi etkinlikten çıkarılamaz.');
    }

    const isParticipant = event.participants.some((p) => p.userId === targetUserId);
    if (!isParticipant) {
      throw new NotFoundException('Bu kullanıcı etkinliğin katılımcısı değil.');
    }

    await this.prisma.$transaction(async (tx) => {
      await tx.eventParticipant.deleteMany({
        where: {
          eventId,
          userId: targetUserId,
        },
      });

      if (event.conversation?.id) {
        await tx.conversationParticipant.deleteMany({
          where: {
            conversationId: event.conversation.id,
            userId: targetUserId,
          },
        });
      }

      await tx.profile.update({
        where: { userId: targetUserId },
        data: { eventsAttended: { decrement: 1 } },
      });
    });

    return { message: 'Katılımcı başarıyla etkinlikten çıkarıldı.' };
  }

  @Cron(CronExpression.EVERY_10_MINUTES)
  async handleExpiredEvents() {
    const now = new Date();

    const expiredEvents = await this.prisma.event.findMany({
      where: {
        isActive: true,
        isCompleted: false,
        eventDate: { lte: now },
      },
      select: {
        id: true,
        title: true,
        hostId: true,
        host: { select: { id: true, fullName: true } },
        participants: {
          select: {
            user: { select: { id: true, fcmToken: true } },
          },
        },
      },
    });

    if (expiredEvents.length === 0) return;

    for (const event of expiredEvents) {
      await this.prisma.event.update({
        where: { id: event.id },
        data: { isCompleted: true },
      });

      for (const participant of event.participants) {
        const targetUser = participant.user;
        if (targetUser && targetUser.id !== event.hostId && targetUser.fcmToken) {
          try {
            await this.firebaseService.sendNotification(
              targetUser.fcmToken,
              'Etkinlik Tamamlandı 🎉',
              `"${event.title}" etkinliği sona erdi. Organizatör ${event.host.fullName} nasıldı? Değerlendirmek için dokunun.`,
            );
          } catch (err) {
            console.error(`[Cron] FCM bildirimi gönderilemedi (${targetUser.id}):`, err);
          }
        }
      }
    }
  }
}
