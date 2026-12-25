import { Module } from '@nestjs/common';
import { FirebaseService } from './firebase.service';

@Module({
  providers: [FirebaseService],
  exports: [FirebaseService], // <-- Burası export edilmiş olmalı
})
export class FirebaseModule {}
