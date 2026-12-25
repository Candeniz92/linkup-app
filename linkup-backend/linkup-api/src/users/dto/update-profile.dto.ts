import { IsOptional, IsString, IsEnum, MaxLength, ValidateIf } from 'class-validator';
import { Gender } from '@prisma/client';

export class UpdateProfileDto {
  @IsOptional()
  @IsString()
  @MaxLength(100)
  fullName?: string;

  @IsOptional()
  @IsString()
  @MaxLength(500)
  bio?: string;

  @IsOptional()
  @ValidateIf((_, val) => val !== null)
  @IsString()
  photoUrl1?: string | null;

  @IsOptional()
  @ValidateIf((_, val) => val !== null)
  @IsString()
  photoUrl2?: string | null;

  @IsOptional()
  @IsEnum(Gender)
  gender?: Gender;
}
