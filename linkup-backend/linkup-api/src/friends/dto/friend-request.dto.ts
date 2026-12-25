import { IsNotEmpty, IsString, IsUUID } from 'class-validator';

export class SendFriendRequestDto {
  @IsNotEmpty()
  @IsString()
  @IsUUID()
  targetUserId: string;
}

export class RespondFriendRequestDto {
  @IsNotEmpty()
  @IsString()
  action: 'ACCEPT' | 'REJECT';
}
