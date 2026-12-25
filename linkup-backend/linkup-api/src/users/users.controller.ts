import { Controller, Get, Patch, Post, Delete, Body, Param, Query, UseGuards } from '@nestjs/common';
import { UsersService } from './users.service';
import { UpdateProfileDto } from './dto/update-profile.dto';
import { JwtAuthGuard } from '../auth/guards/jwt-auth.guard';
import { CurrentUser } from '../auth/decorators/current-user.decorator';

@UseGuards(JwtAuthGuard)
@Controller('users')
export class UsersController {
    @Patch('fcm-token')
  async updateFcmToken(
    @CurrentUser('id') currentUserId: string,
    @Body('fcmToken') token: string, // BURASI DEĞİŞTİ
  ) {
    return this.usersService.updateFcmToken(currentUserId, token);
  }


  constructor(private readonly usersService: UsersService) {}

  @Get('me')
  async getMe(@CurrentUser('id') currentUserId: string) {
    return this.usersService.getMyFullProfile(currentUserId);
  }

  @Patch('me')
  async updateMe(
    @CurrentUser('id') currentUserId: string,
    @Body() dto: UpdateProfileDto,
  ) {
    return this.usersService.updateMyProfile(currentUserId, dto);
  }

  @Delete('me')
  async deleteMe(@CurrentUser('id') currentUserId: string) {
    return this.usersService.deleteMyAccount(currentUserId);
  }

  @Get('nearby')
  async getNearbyUsers(
    @CurrentUser('id') currentUserId: string,
    @Query('lat') lat: string,
    @Query('lng') lng: string,
  ) {
    const parsedLat = lat ? parseFloat(lat) : 38.4350;
    const parsedLng = lng ? parseFloat(lng) : 27.1400;
    return this.usersService.getNearbyUsers(currentUserId, parsedLat, parsedLng);
  }

  @Get(':id')
  async getUserProfile(
    @CurrentUser('id') currentUserId: string,
    @Param('id') targetUserId: string,
  ) {
    return this.usersService.getUserProfile(currentUserId, targetUserId);
  }

  @Post('location')
  async updateLocation(
    @CurrentUser('id') currentUserId: string,
    @Body() body: { lat: number; lng: number },
  ) {
    return this.usersService.updateLocation(currentUserId, body.lat, body.lng);
  }
}
