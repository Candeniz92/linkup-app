import { Injectable, OnModuleInit } from '@nestjs/common';
import { initializeApp, getApps, cert } from 'firebase-admin/app';
import { getMessaging, Message } from 'firebase-admin/messaging';
import * as path from 'path';
import * as fs from 'fs';

@Injectable()
export class FirebaseService implements OnModuleInit {
  onModuleInit() {
    if (getApps().length === 0) {
      const serviceAccountPath = path.join(process.cwd(), 'firebase-adminsdk.json');
      
      if (fs.existsSync(serviceAccountPath)) {
        const serviceAccount = JSON.parse(fs.readFileSync(serviceAccountPath, 'utf8'));
        initializeApp({
          credential: cert(serviceAccount),
        });
        console.log('🔥 Firebase Admin SDK başarıyla başlatıldı.');
      } else {
        console.error('❌ firebase-adminsdk.json ana dizinde bulunamadı!');
      }
    }
  }

  async sendNotification(fcmToken: string, title: string, body: string, dataPayload?: Record<string, string>) {
    try {
      const message: Message = {
        token: fcmToken,
        notification: {
          title,
          body,
        },
        // iOS / APNs için kritik yapılandırma:
        apns: {
          headers: {
            'apns-priority': '10', // Bildirimi anında ekrana düşürür
          },
          payload: {
            aps: {
              alert: {
                title,
                body,
              },
              sound: 'default',
              badge: 1,
              contentAvailable: true, // Arka plan uyandırması
            },
          },
        },
        // Android için:
        android: {
          priority: 'high',
          notification: {
            sound: 'default',
            channelId: 'default_channel',
          },
        },
        data: dataPayload || {},
      };

      const response = await getMessaging().send(message);
      console.log('✅ Bildirim gönderildi. Mesaj ID:', response);
      return { success: true, messageId: response };
    } catch (error: any) {
      console.error(`❌ Bildirim gönderme hatası (Token: ${fcmToken.slice(0, 10)}...):`, error?.message);
      return { success: false, error: error?.message };
    }
  }
}
