import { Controller, Post, Delete, Get, Body, Param, UseGuards, Req } from '@nestjs/common';
import { ModerationService } from './moderation.service';
import { ReportUserDto } from './dto/report-user.dto';
import { JwtAuthGuard } from '../auth/guards/jwt-auth.guard';

@UseGuards(JwtAuthGuard)
@Controller('moderation')
export class ModerationController {
  constructor(private readonly moderationService: ModerationService) {}

  @Post('block/:targetUserId')
  async blockUser(@Req() req: any, @Param('targetUserId') targetUserId: string) {
    return this.moderationService.blockUser(req.user.id, targetUserId);
  }

  @Delete('block/:targetUserId')
  async unblockUser(@Req() req: any, @Param('targetUserId') targetUserId: string) {
    return this.moderationService.unblockUser(req.user.id, targetUserId);
  }

  @Get('blocks')
  async getBlockedUsers(@Req() req: any) {
    return this.moderationService.getBlockedUsers(req.user.id);
  }

  @Post('report')
  async reportUser(@Req() req: any, @Body() dto: ReportUserDto) {
    return this.moderationService.reportUser(req.user.id, dto);
  }
}
