import { IsOptional, IsString } from 'class-validator';

export class UploadBase64Dto {
  @IsOptional()
  @IsString()
  base64Data?: string;

  @IsOptional()
  @IsString()
  fileName?: string;
}
