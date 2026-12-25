import { Module } from '@nestjs/common';
import { FriendsService } from './friends.service';
import { FriendsController } from './friends.controller';
import { PrismaModule } from '../prisma/prisma.module';
import { FirebaseService } from '../firebase/firebase.service';

@Module({
  imports: [PrismaModule],
  controllers: [FriendsController],
  providers: [FriendsService,
    FirebaseService
  ],
  exports: [FriendsService],
})
export class FriendsModule {}
