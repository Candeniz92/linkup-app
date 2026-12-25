import { Controller, Get, Post, Delete, Param, Body, UseGuards } from '@nestjs/common';
import { ChatService } from './chat.service';
import { MessageType } from '@prisma/client';
import { JwtAuthGuard } from '../auth/guards/jwt-auth.guard';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import { Throttle } from '@nestjs/throttler';

@UseGuards(JwtAuthGuard)
@Controller('chat')
export class ChatController {
  constructor(private readonly chatService: ChatService) {}

  @Get('conversations')
  async getMyConversations(@CurrentUser('id') userId: string) {
    return this.chatService.getMyConversations(userId);
  }

  @Post('conversations/direct')
  async getOrCreateDirectConversation(
    @CurrentUser('id') userId: string,
    @Body('targetUserId') targetUserId: string,
  ) {
    return this.chatService.getOrCreateDirectConversation(userId, targetUserId);
  }

  @Get('conversations/:id/messages')
  async getConversationMessages(
    @CurrentUser('id') userId: string,
    @Param('id') conversationId: string,
  ) {
    return this.chatService.getConversationMessages(userId, conversationId);
  }

  @Throttle({ default: { limit: 60, ttl: 60000 } })
  @Post('conversations/:id/read')
  async markAsRead(
    @CurrentUser('id') userId: string,
    @Param('id') conversationId: string,
  ) {
    return this.chatService.markAsRead(userId, conversationId);
  }

  @Throttle({ default: { limit: 45, ttl: 60000 } })
  @Post('conversations/:id/messages')
  async sendConversationMessage(
    @CurrentUser('id') userId: string,
    @Param('id') conversationId: string,
    @Body('content') content: string,
    @Body('mediaUrl') mediaUrl?: string,
    @Body('type') type?: MessageType,
  ) {
    return this.chatService.sendGroupMessage(
      userId,
      conversationId,
      content,
      mediaUrl,
      type || MessageType.TEXT,
    );
  }

  @Throttle({ default: { limit: 45, ttl: 60000 } })
  @Post('direct/:recipientId')
  async sendDirectMessage(
    @CurrentUser('id') userId: string,
    @Param('recipientId') recipientId: string,
    @Body('content') content: string,
    @Body('mediaUrl') mediaUrl?: string,
    @Body('type') type?: MessageType,
  ) {
    const res = await this.chatService.sendDirectMessage(
      userId,
      recipientId,
      content,
      mediaUrl,
      type || MessageType.TEXT,
    );
    return res.message;
  }

  @Delete('conversations/:id')
  async deleteConversation(
    @CurrentUser('id') userId: string,
    @Param('id') conversationId: string,
  ) {
    return this.chatService.deleteConversation(userId, conversationId);
  }
}
