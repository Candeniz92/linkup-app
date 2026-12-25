import { Module } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';
import { ThrottlerModule, ThrottlerGuard } from '@nestjs/throttler';
import { APP_GUARD } from '@nestjs/core';
import { ServeStaticModule } from '@nestjs/serve-static';
import { ScheduleModule } from '@nestjs/schedule';
import * as path from 'path';

import { PrismaModule } from './prisma/prisma.module';
import { AuthModule } from './auth/auth.module';
import { EventsModule } from './events/events.module';
import { UsersModule } from './users/users.module';
import { ChatModule } from './chat/chat.module';
import { RatingsModule } from './ratings/ratings.module';
import { SettingsModule } from './settings/settings.module';
import { FriendsModule } from './friends/friends.module';
import { ModerationModule } from './moderation/moderation.module';
import { MediaModule } from './media/media.module';
import { NotificationsModule } from './notifications/notifications.module';
import { FirebaseService } from './firebase/firebase.service';
import { AdminModule } from './admin/admin.module';

@Module({
  imports: [
    AdminModule,
    NotificationsModule,
    ScheduleModule.forRoot(),
    ConfigModule.forRoot({ isGlobal: true }),
    ServeStaticModule.forRoot({
      rootPath: path.join(process.cwd(), 'uploads'),
      serveRoot: '/uploads',
      serveStaticOptions: {
        maxAge: 30 * 24 * 60 * 60 * 1000, // 30 Gün (milisaniye)
        immutable: true,
        index: false,
        setHeaders: (res) => {
          res.setHeader('Cache-Control', 'public, max-age=2592000, immutable');
        },
      },
    }),
    ThrottlerModule.forRoot([
      {
        ttl: 60000,
        limit: 300,
      },
      {
        name: 'login',
        ttl: 900000,
        limit: 50,
      },
      {
        name: 'register',
        ttl: 3600000,
        limit: 50,
      },
    ]),
    PrismaModule,
    AuthModule,
    EventsModule,
    UsersModule,
    ChatModule,
    RatingsModule,
    SettingsModule,
    FriendsModule,
    ModerationModule,
    MediaModule,
  ],
  providers: [
    {
      provide: APP_GUARD,
      useClass: ThrottlerGuard,
    },
    FirebaseService,
  ],
})
export class AppModule {}
