import { Module, forwardRef } from '@nestjs/common';
import { EventsService } from './events.service';
import { EventsController } from './events.controller';
import { FirebaseService } from '../firebase/firebase.service';
import { ChatModule } from '../chat/chat.module';

@Module({
  imports: [forwardRef(() => ChatModule)],
  controllers: [EventsController],
  providers: [EventsService, FirebaseService],
  exports: [EventsService],
})
export class EventsModule {}
