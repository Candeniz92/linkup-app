import { Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { UpdateProfileDto } from './dto/update-profile.dto';
import { FirebaseService } from '../firebase/firebase.service';
import { FriendshipStatus } from '@prisma/client';

@Injectable()
export class UsersService {
  constructor(
    private prisma: PrismaService,
    private firebaseService: FirebaseService,
  ) {}

  private calculateDistance(lat1: number, lon1: number, lat2: number, lon2: number): number {
    const R = 6371;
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

  private calculateAge(birthDate: Date): number {
    const today = new Date();
    let age = today.getFullYear() - birthDate.getFullYear();
    const m = today.getMonth() - birthDate.getMonth();
    if (m < 0 || (m === 0 && today.getDate() < birthDate.getDate())) {
      age--;
    }
    return age;
  }

  async getMyFullProfile(userId: string) {
    const user = await this.prisma.user.findUnique({
      where: { id: userId },
      select: {
        id: true,
        email: true,
        username: true,
        fullName: true,
        role: true,
        tier: true,
        birthDate: true,
        profile: {
          select: {
            bio: true,
            photoUrl1: true,
            photoUrl2: true,
            gender: true,
            averageRating: true,
            totalRatings: true,
            eventsAttended: true,
            eventsHosted: true,
          },
        },
        settings: true,
      },
    });

    if (!user) {
      throw new NotFoundException('Kullanıcı bulunamadı.');
    }

    const actualFriendsCount = await this.prisma.friendship.count({
      where: {
        status: FriendshipStatus.ACCEPTED,
        OR: [{ requesterId: userId }, { addresseeId: userId }],
      },
    });

    return {
      id: user.id,
      email: user.email,
      username: user.username,
      fullName: user.fullName,
      role: user.role,
      tier: user.tier,
      birthDate: user.birthDate,
      age: this.calculateAge(user.birthDate),
      bio: user.profile?.bio ?? '',
      photoUrl1: user.profile?.photoUrl1 ?? null,
      photoUrl2: user.profile?.photoUrl2 ?? null,
      gender: user.profile?.gender ?? null,
      rating: user.profile?.averageRating ?? 10.0,
      totalRatings: user.profile?.totalRatings ?? 0,
      stats: {
        eventsAttended: user.profile?.eventsAttended ?? 0,
        eventsHosted: user.profile?.eventsHosted ?? 0,
        friendsCount: actualFriendsCount,
      },
      settings: user.settings,
    };
  }

  async updateMyProfile(userId: string, dto: UpdateProfileDto) {
    if (dto.fullName) {
      await this.prisma.user.update({
        where: { id: userId },
        data: { fullName: dto.fullName.trim() },
      });
    }

    await this.prisma.profile.upsert({
      where: { userId },
      create: {
        userId,
        bio: dto.bio?.trim() ?? '',
        photoUrl1: dto.photoUrl1 ? dto.photoUrl1.trim() : null,
        photoUrl2: dto.photoUrl2 ? dto.photoUrl2.trim() : null,
        gender: dto.gender,
      },
      update: {
        bio: dto.bio !== undefined ? dto.bio.trim() : undefined,
        photoUrl1: dto.photoUrl1 !== undefined ? (dto.photoUrl1 ? dto.photoUrl1.trim() : null) : undefined,
        photoUrl2: dto.photoUrl2 !== undefined ? (dto.photoUrl2 ? dto.photoUrl2.trim() : null) : undefined,
        gender: dto.gender !== undefined ? dto.gender : undefined,
      },
    });

    return this.getMyFullProfile(userId);
  }

  async deleteMyAccount(userId: string) {
    const user = await this.prisma.user.findUnique({ where: { id: userId } });
    if (!user) {
      throw new NotFoundException('Kullanıcı bulunamadı.');
    }

    await this.prisma.$transaction([
      this.prisma.message.deleteMany({ where: { senderId: userId } }),
      this.prisma.conversationParticipant.deleteMany({ where: { userId } }),
      this.prisma.eventParticipant.deleteMany({ where: { userId } }),
      this.prisma.event.deleteMany({ where: { hostId: userId } }),
      this.prisma.friendship.deleteMany({
        where: { OR: [{ requesterId: userId }, { addresseeId: userId }] },
      }),
      this.prisma.block.deleteMany({
        where: { OR: [{ blockerId: userId }, { blockedId: userId }] },
      }),
      this.prisma.eventRating.deleteMany({
        where: { OR: [{ raterId: userId }, { ratedId: userId }] },
      }),
      this.prisma.profile.deleteMany({ where: { userId } }),
      this.prisma.userSetting.deleteMany({ where: { userId } }),
      this.prisma.user.delete({ where: { id: userId } }),
    ]);

    return { success: true, message: 'Hesabınız ve ilişkili tüm veriler kalıcı olarak silindi.' };
  }

  async getNearbyUsers(currentUserId: string, lat: number, lng: number, page: number = 1, limit: number = 20) {
    const parsedLat = Number(lat);
    const parsedLng = Number(lng);
    const skip = (Math.max(1, page) - 1) * Math.min(50, Math.max(1, limit));
    const take = Math.min(50, Math.max(1, limit));

    if (!isNaN(parsedLat) && !isNaN(parsedLng)) {
      await this.prisma.user.update({
        where: { id: currentUserId },
        data: { latitude: parsedLat, longitude: parsedLng },
      }).catch(() => null);
    }

    const blocks = await this.prisma.block.findMany({
      where: {
        OR: [
          { blockerId: currentUserId },
          { blockedId: currentUserId },
        ],
      },
      select: { blockerId: true, blockedId: true },
    });

    const excludedUserIds = new Set<string>([currentUserId]);
    blocks.forEach((b) => {
      excludedUserIds.add(b.blockerId);
      excludedUserIds.add(b.blockedId);
    });

    const searchLat = parsedLat;
    const searchLng = parsedLng;

    const searchRadiusKm = 100;
    const latDelta = searchRadiusKm / 111.0;
    const safeCos = Math.max(0.01, Math.cos((searchLat * Math.PI) / 180));
    const lngDelta = searchRadiusKm / (111.0 * safeCos);

    const minLat = searchLat - latDelta;
    const maxLat = searchLat + latDelta;
    const minLng = searchLng - lngDelta;
    const maxLng = searchLng + lngDelta;

    const users = await this.prisma.user.findMany({
      where: {
        id: { notIn: Array.from(excludedUserIds) },
        isBanned: false,
        latitude: { not: null, gte: minLat, lte: maxLat },
        longitude: { not: null, gte: minLng, lte: maxLng },
      },
      select: {
        id: true,
        fullName: true,
        username: true,
        birthDate: true,
        latitude: true,
        longitude: true,
        profile: {
          select: {
            photoUrl1: true,
            photoUrl2: true,
            bio: true,
            averageRating: true,
          },
        },
        settings: {
          select: {
            hideDistance: true,
          },
        },
      },
    });

    const nearbyList = users.map((u) => {
      const distance = this.calculateDistance(searchLat, searchLng, u.latitude!, u.longitude!);
      const isDistanceHidden = u.settings?.hideDistance ?? false;

      return {
        id: u.id,
        fullName: u.fullName,
        username: u.username,
        age: this.calculateAge(u.birthDate),
        rating: u.profile?.averageRating ?? 10.0,
        photoUrl: u.profile?.photoUrl1 ?? null,
        photoUrl1: u.profile?.photoUrl1 ?? null,
        photoUrl2: u.profile?.photoUrl2 ?? null,
        bio: u.profile?.bio ?? '',
        distanceText: isDistanceHidden ? 'Mesafe gizli' : `${distance} km uzaklikta`,
        distanceKm: distance,
      };
    });

    nearbyList.sort((a, b) => a.distanceKm - b.distanceKm);

    return nearbyList.slice(skip, skip + take);
  }

  async getUserProfile(currentUserId: string, targetUserId: string) {
    const user: any = await this.prisma.user.findUnique({
      where: { id: targetUserId },
      select: {
        id: true,
        fullName: true,
        username: true,
        birthDate: true,
        isBanned: true,
        updatedAt: true,
        profile: {
          select: {
            bio: true,
            photoUrl1: true,
            photoUrl2: true,
            averageRating: true,
            totalRatings: true,
            eventsAttended: true,
            eventsHosted: true,
          },
        },
        settings: {
          select: {
            hideOnlineStatus: true,
            hideDistance: true,
          },
        },
        createdEvents: {
          where: { isActive: true, isCompleted: false, eventDate: { gte: new Date() } },
          select: { id: true, title: true, eventDate: true, category: true },
        },
      },
    });

    if (!user || user.isBanned) {
      throw new NotFoundException('Kullanıcı bulunamadı.');
    }

    const friendship = await this.prisma.friendship.findFirst({
      where: {
        OR: [
          { requesterId: currentUserId, addresseeId: targetUserId },
          { requesterId: targetUserId, addresseeId: currentUserId },
        ],
      },
      select: { status: true },
    });

    const targetFriendsCount = await this.prisma.friendship.count({
      where: {
        status: FriendshipStatus.ACCEPTED,
        OR: [{ requesterId: targetUserId }, { addresseeId: targetUserId }],
      },
    });

    // Son 3 dakika içinde aktif işlem yaptıysa çevrimiçi kabul edilir
    const threeMinutesAgo = new Date(Date.now() - 3 * 60 * 1000);
    const isOnline = user.updatedAt ? new Date(user.updatedAt) > threeMinutesAgo : false;

    return {
      id: user.id,
      fullName: user.fullName,
      username: user.username,
      age: this.calculateAge(user.birthDate),
      bio: user.profile?.bio ?? '',
      photoUrl1: user.profile?.photoUrl1 ?? null,
      photoUrl2: user.profile?.photoUrl2 ?? null,
      rating: user.profile?.averageRating ?? 10.0,
      totalRatings: user.profile?.totalRatings ?? 0,
      stats: {
        eventsAttended: user.profile?.eventsAttended ?? 0,
        eventsHosted: user.profile?.eventsHosted ?? 0,
        friendsCount: targetFriendsCount,
      },
      isOnline,
      settings: user.settings,
      activeEvents: user.createdEvents,
      friendshipStatus: friendship ? friendship.status : 'NONE',
    };
  }

  async updateLocation(userId: string, lat: number, lng: number) {
    return this.prisma.user.update({
      where: { id: userId },
      data: {
        latitude: lat,
        longitude: lng,
        updatedAt: new Date(),
      },
      select: { id: true, latitude: true, longitude: true },
    });
  }

  async updateFcmToken(userId: string, token: string) {
    await this.prisma.user.update({
      where: { id: userId },
      data: { fcmToken: token },
    });

    return { message: 'FCM Token guncellendi.' };
  }
}
