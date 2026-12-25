import {
  WebSocketGateway,
  WebSocketServer,
  SubscribeMessage,
  MessageBody,
  ConnectedSocket,
  OnGatewayConnection,
  OnGatewayDisconnect,
} from '@nestjs/websockets';
import { Server, Socket } from 'socket.io';
import { JwtService } from '@nestjs/jwt';
import { ConfigService } from '@nestjs/config';
import { Inject, forwardRef } from '@nestjs/common';
import { ChatService } from './chat.service';
import { MessageType } from '@prisma/client';

interface AuthenticatedSocket extends Socket {
  userId?: string;
}

@WebSocketGateway({
  cors: {
    origin: '*',
  },
  pingInterval: 10000,
  pingTimeout: 5000,
  maxHttpBufferSize: 1e6,
})
export class ChatGateway implements OnGatewayConnection, OnGatewayDisconnect {
  @WebSocketServer()
  server: Server;

  private onlineUsers = new Map<string, Set<string>>();
  private lastMessageTimestamps = new Map<string, number>();

  constructor(
    private readonly jwtService: JwtService,
    private readonly configService: ConfigService,
    @Inject(forwardRef(() => ChatService))
    private readonly chatService: ChatService,
  ) {}

  private isRateLimited(userId: string): boolean {
    const now = Date.now();
    const lastSent = this.lastMessageTimestamps.get(userId) || 0;
    if (now - lastSent < 300) {
      return true;
    }
    this.lastMessageTimestamps.set(userId, now);
    return false;
  }

  async handleConnection(client: AuthenticatedSocket) {
    try {
      let rawToken =
        client.handshake.auth?.token ||
        client.handshake.headers?.authorization;

      if (!rawToken && client.handshake.query?.token) {
        rawToken = client.handshake.query.token as string;
      }

      if (!rawToken) {
        client.disconnect(true);
        return;
      }

      const token = rawToken.toString().replace(/^Bearer\s+/i, '').trim();
      const secret =
        this.configService.get<string>('JWT_ACCESS_SECRET') ||
        process.env.JWT_ACCESS_SECRET ||
        'fallback_secret';

      const payload = this.jwtService.verify(token, { secret });
      client.userId = payload.sub || payload.id;

      if (!client.userId) {
        client.disconnect(true);
        return;
      }

      client.join(`user:${client.userId}`);

      const existing = this.onlineUsers.get(client.userId) || new Set<string>();
      existing.add(client.id);
      this.onlineUsers.set(client.userId, existing);

      if (existing.size === 1) {
        this.server.emit('user_presence', {
          userId: client.userId,
          status: 'ONLINE',
        });
      }
    } catch (err: any) {
      console.warn(`[Socket.IO] Bağlantı reddedildi (${client.id}):`, err.message);
      client.disconnect(true);
    }
  }

  handleDisconnect(client: AuthenticatedSocket) {
    const userId = client.userId;

    if (userId) {
      const existing = this.onlineUsers.get(userId);
      if (existing) {
        existing.delete(client.id);
        if (existing.size === 0) {
          this.onlineUsers.delete(userId);
          this.lastMessageTimestamps.delete(userId);

          this.server.emit('user_presence', {
            userId: userId,
            status: 'OFFLINE',
          });
        }
      }
    }

    try {
      client.rooms.forEach((room) => {
        client.leave(room);
      });
      client.removeAllListeners();
    } catch (_) {}
  }

  @SubscribeMessage('join_room')
  handleJoinRoom(
    @ConnectedSocket() client: AuthenticatedSocket,
    @MessageBody() payload: { conversationId: string },
  ) {
    const convId = payload?.conversationId;
    if (convId) {
      client.join(`conv:${convId}`);
      return { status: 'joined', conversationId: convId };
    }
  }

  @SubscribeMessage('leave_room')
  handleLeaveRoom(
    @ConnectedSocket() client: AuthenticatedSocket,
    @MessageBody() payload: { conversationId: string },
  ) {
    if (payload?.conversationId) {
      client.leave(`conv:${payload.conversationId}`);
      return { status: 'left', conversationId: payload.conversationId };
    }
  }

  @SubscribeMessage('send_message')
  async handleSendMessage(
    @ConnectedSocket() client: AuthenticatedSocket,
    @MessageBody()
    payload: {
      conversationId: string;
      content: string;
      mediaUrl?: string;
      type?: MessageType;
    },
  ) {
    if (!client.userId) return;

    if (this.isRateLimited(client.userId)) {
      return { error: 'Çok hızlı mesaj gönderiyorsunuz. Lütfen biraz bekleyin.' };
    }

    try {
      const message = await this.chatService.sendGroupMessage(
        client.userId,
        payload.conversationId,
        payload.content,
        payload.mediaUrl,
        payload.type || MessageType.TEXT,
      );

      this.server.to(`conv:${payload.conversationId}`).emit('new_message', message);
      return message;
    } catch (err: any) {
      return { error: err.message || 'Mesaj iletilemedi.' };
    }
  }

  @SubscribeMessage('send_direct_message')
  async handleSendDirectMessage(
    @ConnectedSocket() client: AuthenticatedSocket,
    @MessageBody()
    payload: {
      recipientId: string;
      content: string;
      mediaUrl?: string;
      type?: MessageType;
    },
  ) {
    if (!client.userId) return;

    if (this.isRateLimited(client.userId)) {
      return { error: 'Çok hızlı mesaj gönderiyorsunuz. Lütfen biraz bekleyin.' };
    }

    try {
      const result = await this.chatService.sendDirectMessage(
        client.userId,
        payload.recipientId,
        payload.content,
        payload.mediaUrl,
        payload.type || MessageType.TEXT,
      );

      const convId = result.conversation.id;

      this.server.to(`conv:${convId}`).emit('new_message', result.message);
      this.server.to(`user:${payload.recipientId}`).emit('new_message', result.message);
      this.server.to(`user:${client.userId}`).emit('new_message', result.message);

      return result.message;
    } catch (err: any) {
      return { error: err.message || 'Mesaj iletilemedi.' };
    }
  }

  @SubscribeMessage('mark_read')
  async handleMarkRead(
    @ConnectedSocket() client: AuthenticatedSocket,
    @MessageBody() payload: { conversationId: string },
  ) {
    if (!client.userId || !payload.conversationId) return;

    await this.chatService.markAsRead(client.userId, payload.conversationId);

    this.server.to(`conv:${payload.conversationId}`).emit('messages_read', {
      conversationId: payload.conversationId,
      readBy: client.userId,
    });
  }

  @SubscribeMessage('typing')
  handleTyping(
    @ConnectedSocket() client: AuthenticatedSocket,
    @MessageBody() payload: { conversationId: string; isTyping: boolean },
  ) {
    if (!client.userId || !payload.conversationId) return;

    client.to(`conv:${payload.conversationId}`).emit('user_typing', {
      conversationId: payload.conversationId,
      userId: client.userId,
      isTyping: payload.isTyping,
    });
  }
}
