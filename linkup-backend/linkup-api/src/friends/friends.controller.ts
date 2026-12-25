import { Controller, Get, Post, Delete, Param, Body, UseGuards } from '@nestjs/common';
import { FriendsService } from './friends.service';
import { SendFriendRequestDto, RespondFriendRequestDto } from './dto/friend-request.dto';
import { JwtAuthGuard } from '../auth/guards/jwt-auth.guard';
import { CurrentUser } from '../auth/decorators/current-user.decorator';

@UseGuards(JwtAuthGuard)
@Controller('friends')
export class FriendsController {
  constructor(private readonly friendsService: FriendsService) {}

  @Get('requests')
  async getPendingRequests(@CurrentUser('id') userId: string) {
    return this.friendsService.getPendingRequests(userId);
  }

  @Get('list')
  async getMyFriends(@CurrentUser('id') userId: string) {
    return this.friendsService.getMyFriends(userId);
  }

  @Post('request')
  async sendRequest(
    @CurrentUser('id') userId: string,
    @Body() dto: SendFriendRequestDto,
  ) {
    return this.friendsService.sendRequest(userId, dto.targetUserId);
  }

  @Delete('requests/:targetUserId')
  async cancelRequest(
    @CurrentUser('id') userId: string,
    @Param('targetUserId') targetUserId: string,
  ) {
    return this.friendsService.cancelRequest(userId, targetUserId);
  }

  @Post('requests/:id/respond')
  async respondToRequest(
    @CurrentUser('id') userId: string,
    @Param('id') requestId: string,
    @Body() dto: RespondFriendRequestDto,
  ) {
    return this.friendsService.respondToRequest(userId, requestId, dto.action);
  }

  @Delete(':targetUserId')
  async removeFriend(
    @CurrentUser('id') userId: string,
    @Param('targetUserId') targetUserId: string,
  ) {
    return this.friendsService.removeFriend(userId, targetUserId);
  }
}
