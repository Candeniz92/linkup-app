import { Module } from '@nestjs/common';
import { UsersController } from './users.controller';
import { UsersService } from './users.service';
// 1. FirebaseService importunu ekle
import { FirebaseService } from '../firebase/firebase.service'; 

@Module({
  // imports ve controllers dizileri mevcut halinde kalabilir
  controllers: [UsersController],
  providers: [
    UsersService, 
    FirebaseService // 2. FirebaseService'i sağlayıcılar listesine ekle
  ], 
})
export class UsersModule {}
