import { Controller, Post, Get, Delete, Body, Param, Query, UseGuards } from '@nestjs/common';
import { EventsService } from './events.service';
import { CreateEventDto } from './dto/create-event.dto';
import { GetNearbyEventsDto } from './dto/get-nearby-events.dto';
import { JwtAuthGuard } from '../auth/guards/jwt-auth.guard';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import { Throttle } from '@nestjs/throttler';

@UseGuards(JwtAuthGuard)
@Controller('events')
export class EventsController {
  constructor(private readonly eventsService: EventsService) {}

  @Throttle({ default: { limit: 10, ttl: 86400000 } })
  @Post()
  async createEvent(@CurrentUser() user: any, @Body() dto: CreateEventDto) {
    return this.eventsService.createEvent(user.id, dto);
  }

  @Get('nearby')
  async getNearby(@CurrentUser() user: any, @Query() query: GetNearbyEventsDto) {
    return this.eventsService.getNearbyEvents(user, query);
  }

  @Post(':id/join')
  async joinEvent(
    @CurrentUser() user: any,
    @Param('id') eventId: string,
    @Body() coords?: { lat: number; lng: number },
  ) {
    return this.eventsService.joinEvent(user.id, user.tier, eventId, coords);
  }

  @Get(':id/participants')
  async getParticipants(@Param('id') eventId: string) {
    return this.eventsService.getEventParticipants(eventId);
  }

  @Delete(':id/participants/:targetUserId')
  async removeParticipant(
    @CurrentUser() user: any,
    @Param('id') eventId: string,
    @Param('targetUserId') targetUserId: string,
  ) {
    return this.eventsService.removeParticipant(user.id, eventId, targetUserId);
  }

  @Delete(':id')
  async deleteEvent(@CurrentUser() user: any, @Param('id') eventId: string) {
    return this.eventsService.deleteEvent(user.id, eventId);
  }
}
