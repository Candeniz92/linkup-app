import { Injectable, BadRequestException, UnauthorizedException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { RegisterDto, LoginDto } from './dto/register.dto';
import { JwtService } from '@nestjs/jwt';
import * as bcrypt from 'bcrypt';

@Injectable()
export class AuthService {
  constructor(
    private prisma: PrismaService,
    private jwtService: JwtService,
  ) {}

  async register(dto: RegisterDto) {
    const existingUser = await this.prisma.user.findFirst({
      where: {
        OR: [{ email: dto.email.trim().toLowerCase() }, { username: dto.username.trim().toLowerCase() }],
      },
    });

    if (existingUser) {
      throw new BadRequestException('Bu e-posta veya kullanici adi zaten kullanimda.');
    }

    const salt = await bcrypt.genSalt(10);
    const passwordHash = await bcrypt.hash(dto.password, salt);

    const user = await this.prisma.user.create({
      data: {
        email: dto.email.trim().toLowerCase(),
        username: dto.username.trim().toLowerCase(),
        fullName: dto.fullName.trim(),
        passwordHash,
        birthDate: new Date(dto.birthDate),
        profile: {
          create: {},
        },
        settings: {
          create: {},
        },
      },
      select: {
        id: true,
        email: true,
        username: true,
        fullName: true,
        role: true,
        tier: true,
      },
    });

    const tokens = await this.generateTokens(user.id, user.email, user.role);

    return {
      message: 'Kayit basariyla tamamlandi.',
      user,
      ...tokens,
    };
  }

  async login(dto: LoginDto) {
    const user = await this.prisma.user.findUnique({
      where: { email: dto.email.trim().toLowerCase() },
    });

    if (!user) {
      throw new UnauthorizedException('E-posta veya sifre hatali.');
    }

    // 1. Şifre doğrulaması
    const isMatch = await bcrypt.compare(dto.password, user.passwordHash);
    if (!isMatch) {
      throw new UnauthorizedException('E-posta veya sifre hatali.');
    }

    // 2. Ban kontrolü (JwtStrategy ile aynı hata metni)
    if (user.isBanned) {
      throw new UnauthorizedException('Hesap askiya alinmis.');
    }

    const tokens = await this.generateTokens(user.id, user.email, user.role);

    return {
      message: 'Giris basarili.',
      user: {
        id: user.id,
        email: user.email,
        username: user.username,
        fullName: user.fullName,
        role: user.role,
        tier: user.tier,
      },
      ...tokens,
    };
  }

  private async generateTokens(userId: string, email: string, role: string) {
    const payload = { sub: userId, email, role };

    const accessSecret = process.env.JWT_ACCESS_SECRET || 'fallback_secret';
    const refreshSecret = process.env.JWT_REFRESH_SECRET || 'fallback_secret_refresh';

    const accessToken = await this.jwtService.signAsync(payload, {
      secret: accessSecret,
      expiresIn: '7d',
    });

    const refreshToken = await this.jwtService.signAsync(payload, {
      secret: refreshSecret,
      expiresIn: '7d',
    });

    return { accessToken, refreshToken };
  }
}
