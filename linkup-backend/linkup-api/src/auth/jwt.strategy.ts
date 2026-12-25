import { Injectable, UnauthorizedException } from '@nestjs/common';
import { PassportStrategy } from '@nestjs/passport';
import { ExtractJwt, Strategy } from 'passport-jwt';
import { PrismaService } from '../prisma/prisma.service';

export interface JwtPayload {
  sub: string;
  email: string;
  role: string;
}

@Injectable()
export class JwtStrategy extends PassportStrategy(Strategy) {
  constructor(private prisma: PrismaService) {
    super({
      jwtFromRequest: ExtractJwt.fromAuthHeaderAsBearerToken(),
      ignoreExpiration: false,
      secretOrKey: process.env.JWT_ACCESS_SECRET || 'fallback_secret',
    });
  }

  async validate(payload: JwtPayload) {
    console.log('[JwtStrategy] Payload alindi:', payload);

    if (!payload?.sub) {
      console.warn('[JwtStrategy] Payload icinde sub alani yok!');
      throw new UnauthorizedException('Gecersiz token payload.');
    }

    const user = await this.prisma.user.findUnique({
      where: { id: payload.sub },
      select: {
        id: true,
        email: true,
        username: true,
        fullName: true,
        role: true,
        tier: true,
        isBanned: true,
      },
    });

    if (!user) {
      console.warn(`[JwtStrategy] Kullanici DB'de bulunamadi. ID: ${payload.sub}`);
      throw new UnauthorizedException('Kullanici bulunamadi.');
    }

    if (user.isBanned) {
      console.warn(`[JwtStrategy] Kullanici askiya alinmis. ID: ${user.id}`);
      throw new UnauthorizedException('Hesap askiya alinmis.');
    }

    return user;
  }
}
