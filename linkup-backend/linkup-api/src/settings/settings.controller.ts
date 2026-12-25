import { Controller, Patch, Delete, Body, UseGuards } from '@nestjs/common';
import { SettingsService } from './settings.service';
import { JwtAuthGuard } from '../auth/guards/jwt-auth.guard';
import { CurrentUser } from '../auth/decorators/current-user.decorator';

@UseGuards(JwtAuthGuard)
@Controller('settings')
export class SettingsController {
  constructor(private readonly settingsService: SettingsService) {}

  @Patch('privacy')
  async updatePrivacy(@CurrentUser() user: any, @Body() body: any) {
    return this.settingsService.updatePrivacySettings(user.id, user.tier, body);
  }

  @Delete('account')
  async deleteAccount(@CurrentUser('id') userId: string) {
    return this.settingsService.deleteAccount(userId);
  }
}
