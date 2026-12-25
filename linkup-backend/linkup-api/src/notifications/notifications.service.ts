import { Injectable, Logger } from '@nestjs/common';
import { initializeApp, getApps, cert } from 'firebase-admin/app';
import { getMessaging } from 'firebase-admin/messaging';
import * as path from 'path';
import * as fs from 'fs';
import { PrismaService } from '../prisma/prisma.service';

@Injectable()
export class NotificationsService {
  private readonly logger = new Logger(NotificationsService.name);

  constructor(private readonly prisma: PrismaService) {
    const serviceAccountPath = path.join(process.cwd(), 'firebase-admin.json');
    try {
      if (fs.existsSync(serviceAccountPath) && getApps().length === 0) {
        initializeApp({
          credential: cert(serviceAccountPath),
        });
        this.logger.log('Firebase Admin başarıyla başlatıldı.');
      }
    } catch (error) {
      this.logger.error('Firebase Admin başlatılamadı:', error);
    }
  }

  async sendPushToUser(userId: string, title: string, body: string, payload?: Record<string, string>) {
    const user = await this.prisma.user.findUnique({
      where: { id: userId },
      select: { fcmToken: true },
    });

    if (!user || !user.fcmToken) {
      return false; // Kullanıcının cihaz token'ı yok
    }

    try {
      await getMessaging().send({
        token: user.fcmToken,
        notification: { title, body },
        data: payload || {},
      });
      return true;
    } catch (error) {
      this.logger.error(`Bildirim hatası (${userId}):`, error);
      return false;
    }
  }
}
