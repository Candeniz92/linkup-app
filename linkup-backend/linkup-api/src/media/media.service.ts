import { Injectable, BadRequestException } from '@nestjs/common';
import sharp from 'sharp';
import * as path from 'path';
import * as fs from 'fs';
import { v4 as uuidv4 } from 'uuid';

export interface ProcessedMedia {
  originalUrl: string;
  thumbnailUrl: string;
}

export interface UploadedFileDto {
  fieldname: string;
  originalname: string;
  encoding: string;
  mimetype: string;
  buffer: Buffer;
  size: number;
}

@Injectable()
export class MediaService {
  private readonly uploadRoot = path.join(process.cwd(), 'uploads');

  constructor() {
    this.ensureDirectories();
  }

  private ensureDirectories() {
    const dirs = ['profiles', 'events', 'chats', 'thumbnails'].map((d) =>
      path.join(this.uploadRoot, d),
    );
    for (const dir of dirs) {
      if (!fs.existsSync(dir)) {
        fs.mkdirSync(dir, { recursive: true });
      }
    }
  }

  async processImage(
    file: UploadedFileDto,
    folder: 'profiles' | 'events' | 'chats',
  ): Promise<ProcessedMedia> {
    if (!file || !file.buffer) {
      throw new BadRequestException('Geçerli bir resim dosyası yüklenmedi.');
    }

    const allowedMimeTypes = [
      'image/jpeg',
      'image/jpg',
      'image/png',
      'image/webp',
      'image/heic',
      'application/octet-stream',
    ];
    if (!allowedMimeTypes.includes(file.mimetype)) {
      throw new BadRequestException('Yalnızca JPEG, PNG, WebP veya HEIC formatları desteklenmektedir.');
    }

    const uniqueId = uuidv4();
    const mainFileName = `${uniqueId}.webp`;
    const thumbFileName = `${uniqueId}_thumb.webp`;

    const mainFilePath = path.join(this.uploadRoot, folder, mainFileName);
    const thumbFilePath = path.join(this.uploadRoot, 'thumbnails', thumbFileName);

    try {
      // 1. Ana görsel (Max 1280x1280, WebP, %82 kalite, EXIF yönünü koru)
      await sharp(file.buffer)
        .rotate()
        .resize(1280, 1280, { fit: 'inside', withoutEnlargement: true })
        .webp({ quality: 82 })
        .toFile(mainFilePath);

      // 2. Thumbnail (Kare 300x300 kaplama, WebP, %75 kalite)
      await sharp(file.buffer)
        .rotate()
        .resize(300, 300, { fit: 'cover' })
        .webp({ quality: 75 })
        .toFile(thumbFilePath);

      return {
        originalUrl: `/uploads/${folder}/${mainFileName}`,
        thumbnailUrl: `/uploads/thumbnails/${thumbFileName}`,
      };
    } catch (error) {
      throw new BadRequestException('Görsel optimize edilirken bir hata oluştu.');
    }
  }
}
