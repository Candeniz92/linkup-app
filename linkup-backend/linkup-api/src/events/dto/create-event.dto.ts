import { IsEnum, IsInt, IsISO8601, IsNotEmpty, IsNumber, IsString, Max, MaxLength, Min, MinLength } from 'class-validator';
import { EventCategory } from '@prisma/client';

export class CreateEventDto {
  @IsString()
  @IsNotEmpty()
  @MinLength(5)
  @MaxLength(100)
  title: string;

  @IsString()
  @IsNotEmpty()
  @MinLength(10)
  @MaxLength(1000)
  description: string;

  @IsEnum(EventCategory, { message: 'Gecerli bir kategori seciniz.' })
  category: EventCategory;

  @IsISO8601({}, { message: 'Gecerli bir tarih formatı giriniz (ISO8601).' })
  eventDate: string;

  @IsInt()
  @Min(2)
  @Max(50)
  maxGuests: number;

  @IsNumber()
  @Min(-90)
  @Max(90)
  latitude: number;

  @IsNumber()
  @Min(-180)
  @Max(180)
  longitude: number;
}
