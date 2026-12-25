import { IsEmail, IsNotEmpty, IsString, MinLength, Matches, Validate } from 'class-validator';
import { ValidatorConstraint, ValidatorConstraintInterface, ValidationArguments } from 'class-validator';

// 18 yaş kontrolü kuralı
@ValidatorConstraint({ name: 'is18OrOlder', async: false })
export class Is18OrOlderConstraint implements ValidatorConstraintInterface {
  validate(birthDate: string, args: ValidationArguments) {
    if (!birthDate) return false;
    const date = new Date(birthDate);
    if (isNaN(date.getTime())) return false;

    const today = new Date();
    let age = today.getFullYear() - date.getFullYear();
    const monthDiff = today.getMonth() - date.getMonth();
    
    if (monthDiff < 0 || (monthDiff === 0 && today.getDate() < date.getDate())) {
      age--;
    }
    return age >= 18;
  }

  defaultMessage(args: ValidationArguments) {
    return 'LinkUp kullanmak icin en az 18 yasinda olmalisiniz.';
  }
}

export class RegisterDto {
  @IsEmail({}, { message: 'Gecerli bir e-posta adresi giriniz.' })
  email: string;

  @IsString()
  @IsNotEmpty()
  @MinLength(3, { message: 'Kullanici adi en az 3 karakter olmalidir.' })
  @Matches(/^[a-zA-Z0-9_]+$/, { message: 'Kullanici adi sadece harf, rakam ve alt cizgi icerebilir.' })
  username: string;

  @IsString()
  @IsNotEmpty()
  fullName: string;

  @IsString()
  @MinLength(8, { message: 'Sifre en az 8 karakter olmalidir.' })
  password: string;

  @IsString()
  @Validate(Is18OrOlderConstraint)
  birthDate: string; // ISO format (YYYY-MM-DD)
}

export class LoginDto {
  @IsEmail({}, { message: 'Gecerli bir e-posta adresi giriniz.' })
  email: string;

  @IsString()
  @IsNotEmpty()
  password: string;
}
