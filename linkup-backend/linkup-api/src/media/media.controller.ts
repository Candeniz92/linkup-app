import {
  Controller,
  Post,
  UploadedFile,
  UseInterceptors,
  UseGuards,
  Query,
  Body,
  BadRequestException,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { memoryStorage } from 'multer';
import { MediaService } from './media.service';
import type { UploadedFileDto } from './media.service';
import { JwtAuthGuard } from '../auth/guards/jwt-auth.guard';
import { UploadBase64Dto } from './dto/upload-base64.dto';

@UseGuards(JwtAuthGuard)
@Controller('media')
export class MediaController {
  constructor(private readonly mediaService: MediaService) {}

  @Post('upload')
  @UseInterceptors(
    FileInterceptor('file', {
      storage: memoryStorage(), // Dosyanın doğrudan RAM (Buffer) üzerine gelmesini garanti eder
      limits: { fileSize: 15 * 1024 * 1024 }, // Max 15 MB
    }),
  )
  async uploadFile(
    @UploadedFile() file: Express.Multer.File | undefined,
    @Query('type') type: 'profiles' | 'events' | 'chats' = 'profiles',
    @Body() body: UploadBase64Dto,
  ) {
    if (!['profiles', 'events', 'chats'].includes(type)) {
      throw new BadRequestException('Geçersiz dosya kategorisi.');
    }

    // 1. Multipart dosya kontrolü
    if (file && file.buffer) {
      const dto: UploadedFileDto = {
        fieldname: file.fieldname,
        originalname: file.originalname,
        encoding: file.encoding,
        mimetype: file.mimetype,
        buffer: file.buffer,
        size: file.size,
      };
      return this.mediaService.processImage(dto, type);
    }

    // 2. Base64 verisi kontrolü
    if (body && body.base64Data) {
      const base64Clean = body.base64Data.replace(/^data:image\/\w+;base64,/, '');
      const buffer = Buffer.from(base64Clean, 'base64');
      const syntheticFile: UploadedFileDto = {
        fieldname: 'file',
        originalname: body.fileName || 'upload.jpg',
        encoding: '7bit',
        mimetype: 'image/jpeg',
        buffer,
        size: buffer.length,
      };
      return this.mediaService.processImage(syntheticFile, type);
    }

    throw new BadRequestException('Lütfen geçerli bir dosya seçiniz.');
  }
}
