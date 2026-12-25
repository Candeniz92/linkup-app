import { Module, forwardRef } from '@nestjs/common';
import { JwtModule } from '@nestjs/jwt';
import { ConfigModule } from '@nestjs/config';
import { ChatService } from './chat.service';
import { ChatController } from './chat.controller';
import { ChatGateway } from './chat.gateway';
import { FirebaseService } from '../firebase/firebase.service';

@Module({
  imports: [
    ConfigModule,
    JwtModule.register({}),
  ],
  controllers: [ChatController],
  providers: [
    ChatService, 
    ChatGateway, 
    FirebaseService,
  ],
  exports: [ChatService, ChatGateway],
})
export class ChatModule {}
