import { IsNotEmpty, IsString, IsUUID } from 'class-validator';

export class ReportUserDto {
  @IsUUID()
  @IsNotEmpty()
  reportedId: string;

  @IsString()
  @IsNotEmpty()
  reason: string;
}
