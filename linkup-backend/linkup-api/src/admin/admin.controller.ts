import { Controller, Get, Post, Query, Param, Body, Res, UnauthorizedException } from '@nestjs/common';
import type { Response } from 'express';
import { PrismaService } from '../prisma/prisma.service';
import { FirebaseService } from '../firebase/firebase.service';
import { MembershipTier, SubscriptionPeriod, SubscriptionStatus } from '@prisma/client';
import { IsNotEmpty, IsString } from 'class-validator';

const ADMIN_KEY = 'candeniz'; // Panele giriş anahtarın

// Formdan gelen verilerin ValidationPipe tarafından silinmesini önleyen DTO
export class SendNotificationDto {
  @IsString()
  @IsNotEmpty()
  targetUserId: string;

  @IsString()
  @IsNotEmpty()
  title: string;

  @IsString()
  @IsNotEmpty()
  body: string;
}

@Controller('admin')
export class AdminController {
  constructor(
    private readonly prisma: PrismaService,
    private readonly firebaseService: FirebaseService,
  ) {}

  private checkAuth(key: string) {
    if (key !== ADMIN_KEY) {
      throw new UnauthorizedException('Geçersiz Admin Anahtarı!');
    }
  }

  @Get()
  async getDashboard(@Query('key') key: string, @Res() res: Response) {
    if (key !== ADMIN_KEY) {
      return res.send(`
        <!DOCTYPE html>
        <html lang="tr">
        <head>
          <meta charset="UTF-8">
          <meta name="viewport" content="width=device-width, initial-scale=1.0">
          <title>LinkUp Admin Girişi</title>
          <link href="https://fonts.googleapis.com/css2?family=Plus+Jakarta+Sans:wght@400;600;700&display=swap" rel="stylesheet">
          <style>
            * { box-sizing: border-box; margin: 0; padding: 0; font-family: 'Plus Jakarta Sans', sans-serif; }
            body {
              background: radial-gradient(circle at top left, #1e1b4b, #0b0f17 60%);
              min-height: 100vh;
              display: flex;
              align-items: center;
              justify-content: center;
              color: #f8fafc;
            }
            .login-card {
              background: rgba(23, 29, 45, 0.75);
              backdrop-filter: blur(16px);
              border: 1px solid rgba(255, 255, 255, 0.1);
              padding: 40px;
              border-radius: 24px;
              width: 100%;
              max-width: 400px;
              box-shadow: 0 25px 50px -12px rgba(0, 0, 0, 0.5);
              text-align: center;
            }
            .logo { font-size: 32px; font-weight: 800; background: linear-gradient(135deg, #6366f1, #a855f7); -webkit-background-clip: text; -webkit-text-fill-color: transparent; margin-bottom: 8px; }
            .subtitle { font-size: 14px; color: #94a3b8; margin-bottom: 28px; }
            input {
              width: 100%;
              padding: 14px 18px;
              background: rgba(15, 23, 42, 0.6);
              border: 1px solid rgba(255, 255, 255, 0.12);
              border-radius: 14px;
              color: white;
              font-size: 15px;
              outline: none;
              margin-bottom: 20px;
              transition: all 0.2s;
            }
            input:focus { border-color: #6366f1; box-shadow: 0 0 0 3px rgba(99, 102, 241, 0.25); }
            button {
              width: 100%;
              padding: 14px;
              background: linear-gradient(135deg, #4f46e5, #7c3aed);
              border: none;
              border-radius: 14px;
              color: white;
              font-weight: 700;
              font-size: 15px;
              cursor: pointer;
              transition: transform 0.15s, opacity 0.2s;
            }
            button:hover { opacity: 0.95; transform: translateY(-1px); }
          </style>
        </head>
        <body>
          <div class="login-card">
            <div class="logo">⚡ LinkUp</div>
            <div class="subtitle">Yetkili Yönetici Doğrulaması</div>
            <form method="GET" action="/admin">
              <input type="password" name="key" placeholder="Güvenlik Anahtarı" required autofocus>
              <button type="submit">Panele Bağlan</button>
            </form>
          </div>
        </body>
        </html>
      `);
    }

    const [events, users, reports] = await Promise.all([
      this.prisma.event.findMany({
        orderBy: { createdAt: 'desc' },
        include: { host: true, _count: { select: { participants: true } } },
      }),
      this.prisma.user.findMany({
        orderBy: { createdAt: 'desc' },
        take: 100,
      }),
      (this.prisma as any).report?.findMany({
        orderBy: { createdAt: 'desc' },
        include: {
          reporter: { select: { id: true, fullName: true, username: true, email: true } },
          reported: { select: { id: true, fullName: true, username: true, email: true, isBanned: true } },
        },
      }) || [],
    ]);

    const proUsersCount = users.filter((u: any) => u.tier === 'PRO').length;
    const activeEventsCount = events.filter((e: any) => e.isActive).length;

    return res.send(`
      <!DOCTYPE html>
      <html lang="tr">
      <head>
        <meta charset="UTF-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <title>LinkUp Admin Terminal</title>
        <link href="https://fonts.googleapis.com/css2?family=Plus+Jakarta+Sans:wght@400;500;600;700;800&display=swap" rel="stylesheet">
        <link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/bootstrap-icons@1.11.3/font/bootstrap-icons.min.css">
        <style>
          :root {
            --bg-base: #090d16;
            --surface: rgba(19, 26, 42, 0.7);
            --surface-hover: rgba(28, 38, 62, 0.8);
            --border: rgba(255, 255, 255, 0.08);
            --border-highlight: rgba(99, 102, 241, 0.3);
            --text-primary: #f8fafc;
            --text-secondary: #94a3b8;
            --text-muted: #64748b;
            --accent: #6366f1;
            --accent-gradient: linear-gradient(135deg, #6366f1 0%, #a855f7 100%);
            --danger: #ef4444;
            --warning: #f59e0b;
            --success: #10b981;
          }

          * { box-sizing: border-box; margin: 0; padding: 0; font-family: 'Plus Jakarta Sans', sans-serif; }
          body {
            background-color: var(--bg-base);
            background-image: 
              radial-gradient(at 10% 10%, rgba(99, 102, 241, 0.15) 0px, transparent 50%),
              radial-gradient(at 90% 90%, rgba(168, 85, 247, 0.12) 0px, transparent 50%);
            color: var(--text-primary);
            min-height: 100vh;
            padding: 32px 48px;
          }

          .header {
            display: flex;
            justify-content: space-between;
            align-items: center;
            margin-bottom: 36px;
            padding-bottom: 24px;
            border-bottom: 1px solid var(--border);
          }
          .brand { display: flex; align-items: center; gap: 14px; }
          .brand-logo {
            width: 44px;
            height: 44px;
            border-radius: 12px;
            background: var(--accent-gradient);
            display: flex;
            align-items: center;
            justify-content: center;
            font-size: 22px;
            box-shadow: 0 8px 16px -4px rgba(99, 102, 241, 0.5);
          }
          .brand-text h1 { font-size: 22px; font-weight: 800; letter-spacing: -0.5px; }
          .brand-text span { font-size: 12px; color: var(--text-secondary); text-transform: uppercase; letter-spacing: 1px; font-weight: 600; }
          .system-status {
            display: inline-flex;
            align-items: center;
            gap: 8px;
            padding: 8px 16px;
            background: rgba(16, 185, 129, 0.1);
            border: 1px solid rgba(16, 185, 129, 0.25);
            border-radius: 999px;
            color: #34d399;
            font-size: 13px;
            font-weight: 600;
          }
          .status-pulse { width: 8px; height: 8px; border-radius: 50%; background: #34d399; box-shadow: 0 0 10px #34d399; }

          .stats-grid {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(240px, 1fr));
            gap: 20px;
            margin-bottom: 40px;
          }
          .stat-card {
            background: var(--surface);
            backdrop-filter: blur(12px);
            border: 1px solid var(--border);
            border-radius: 20px;
            padding: 22px;
            display: flex;
            align-items: center;
            gap: 18px;
            transition: transform 0.2s, border-color 0.2s;
          }
          .stat-card:hover { transform: translateY(-3px); border-color: var(--border-highlight); }
          .stat-icon {
            width: 52px;
            height: 52px;
            border-radius: 16px;
            display: flex;
            align-items: center;
            justify-content: center;
            font-size: 24px;
          }
          .stat-val { font-size: 28px; font-weight: 800; margin-bottom: 2px; }
          .stat-label { font-size: 13px; color: var(--text-secondary); font-weight: 500; }

          .content-card {
            background: var(--surface);
            backdrop-filter: blur(16px);
            border: 1px solid var(--border);
            border-radius: 24px;
            margin-bottom: 36px;
            overflow: hidden;
            box-shadow: 0 20px 40px -15px rgba(0, 0, 0, 0.3);
          }
          .card-header-custom {
            padding: 20px 28px;
            display: flex;
            justify-content: space-between;
            align-items: center;
            border-bottom: 1px solid var(--border);
          }
          .card-title { font-size: 17px; font-weight: 700; display: flex; align-items: center; gap: 10px; }
          .search-input {
            padding: 8px 16px;
            background: rgba(15, 23, 42, 0.6);
            border: 1px solid var(--border);
            border-radius: 12px;
            color: white;
            font-size: 13px;
            outline: none;
            width: 260px;
            transition: all 0.2s;
          }
          .search-input:focus { border-color: var(--accent); box-shadow: 0 0 0 2px rgba(99, 102, 241, 0.2); }

          .form-control-custom {
            width: 100%;
            padding: 12px 16px;
            background: rgba(15, 23, 42, 0.6);
            border: 1px solid var(--border);
            border-radius: 12px;
            color: white;
            font-size: 14px;
            outline: none;
            margin-bottom: 16px;
            transition: all 0.2s;
          }
          .form-control-custom:focus {
            border-color: var(--accent);
            box-shadow: 0 0 0 2px rgba(99, 102, 241, 0.2);
          }
          textarea.form-control-custom {
            min-height: 90px;
            resize: vertical;
          }

          table { width: 100%; border-collapse: collapse; text-align: left; }
          th {
            background: rgba(15, 23, 42, 0.4);
            padding: 14px 24px;
            font-size: 12px;
            font-weight: 600;
            color: var(--text-muted);
            text-transform: uppercase;
            letter-spacing: 0.5px;
            border-bottom: 1px solid var(--border);
          }
          td {
            padding: 16px 24px;
            font-size: 14px;
            border-bottom: 1px solid var(--border);
            vertical-align: middle;
          }
          tbody tr { transition: background 0.15s; }
          tbody tr:hover { background: var(--surface-hover); }
          tbody tr:last-child td { border-bottom: none; }

          .badge-modern {
            display: inline-flex;
            align-items: center;
            gap: 5px;
            padding: 4px 10px;
            border-radius: 8px;
            font-size: 11px;
            font-weight: 700;
          }
          .badge-pro {
            background: linear-gradient(135deg, rgba(245, 158, 11, 0.2), rgba(217, 119, 6, 0.3));
            color: #fbbf24;
            border: 1px solid rgba(251, 191, 36, 0.4);
          }
          .badge-free {
            background: rgba(148, 163, 184, 0.1);
            color: #94a3b8;
            border: 1px solid rgba(148, 163, 184, 0.2);
          }
          .badge-active {
            background: rgba(16, 185, 129, 0.15);
            color: #34d399;
            border: 1px solid rgba(16, 185, 129, 0.3);
          }
          .badge-banned {
            background: rgba(239, 68, 68, 0.15);
            color: #f87171;
            border: 1px solid rgba(239, 68, 68, 0.3);
          }
          .badge-category {
            background: rgba(99, 102, 241, 0.15);
            color: #a5b4fc;
            border: 1px solid rgba(99, 102, 241, 0.3);
          }

          .action-group { display: flex; gap: 6px; }
          .btn-action {
            display: inline-flex;
            align-items: center;
            gap: 5px;
            padding: 6px 12px;
            border-radius: 8px;
            font-size: 12px;
            font-weight: 600;
            border: 1px solid transparent;
            cursor: pointer;
            transition: all 0.15s;
          }
          .btn-action:hover { transform: translateY(-1px); }
          .btn-pro {
            background: rgba(245, 158, 11, 0.15);
            color: #fbbf24;
            border-color: rgba(245, 158, 11, 0.3);
          }
          .btn-pro:hover { background: #f59e0b; color: #000; }
          .btn-free {
            background: rgba(148, 163, 184, 0.1);
            color: #cbd5e1;
            border-color: rgba(148, 163, 184, 0.2);
          }
          .btn-free:hover { background: #64748b; color: white; }
          .btn-ban {
            background: rgba(239, 68, 68, 0.1);
            color: #f87171;
            border-color: rgba(239, 68, 68, 0.25);
          }
          .btn-ban:hover { background: #ef4444; color: white; }
          .btn-unban {
            background: rgba(16, 185, 129, 0.1);
            color: #34d399;
            border-color: rgba(16, 185, 129, 0.25);
          }
          .btn-unban:hover { background: #10b981; color: white; }
          .btn-delete {
            background: transparent;
            color: #64748b;
            border-color: var(--border);
          }
          .btn-delete:hover { background: #dc2626; color: white; border-color: transparent; }

          .btn-send-notif {
            padding: 12px 24px;
            background: var(--accent-gradient);
            color: white;
            font-weight: 700;
            border: none;
            border-radius: 12px;
            font-size: 14px;
            cursor: pointer;
            display: inline-flex;
            align-items: center;
            gap: 8px;
            box-shadow: 0 4px 14px rgba(99, 102, 241, 0.4);
            transition: all 0.2s;
          }
          .btn-send-notif:hover {
            transform: translateY(-1px);
            box-shadow: 0 6px 20px rgba(99, 102, 241, 0.6);
          }

          .reason-bubble {
            background: rgba(15, 23, 42, 0.6);
            border: 1px solid var(--border);
            padding: 8px 12px;
            border-radius: 10px;
            font-size: 13px;
            color: #fde047;
            max-width: 380px;
            line-height: 1.4;
          }
          .user-meta { display: flex; flex-direction: column; }
          .user-name { font-weight: 700; color: var(--text-primary); }
          .user-handle { font-size: 12px; color: var(--text-secondary); }
        </style>
      </head>
      <body>

        <header class="header">
          <div class="brand">
            <div class="brand-logo">⚡</div>
            <div class="brand-text">
              <h1>LinkUp Management Hub</h1>
              <span>Canlı Kontrol Konsolu</span>
            </div>
          </div>
          <div class="system-status">
            <div class="status-pulse"></div>
            Sistem Aktif & İzleniyor
          </div>
        </header>

        <section class="stats-grid">
          <div class="stat-card">
            <div class="stat-icon" style="background: rgba(99, 102, 241, 0.15); color: #818cf8;">
              <i class="bi bi-people-fill"></i>
            </div>
            <div>
              <div class="stat-val">${users.length}</div>
              <div class="stat-label">Toplam Kullanıcı</div>
            </div>
          </div>

          <div class="stat-card">
            <div class="stat-icon" style="background: rgba(245, 158, 11, 0.15); color: #fbbf24;">
              <i class="bi bi-stars"></i>
            </div>
            <div>
              <div class="stat-val">${proUsersCount}</div>
              <div class="stat-label">PRO Abonelik</div>
            </div>
          </div>

          <div class="stat-card">
            <div class="stat-icon" style="background: rgba(16, 185, 129, 0.15); color: #34d399;">
              <i class="bi bi-calendar2-check-fill"></i>
            </div>
            <div>
              <div class="stat-val">${activeEventsCount}</div>
              <div class="stat-label">Aktif Etkinlik</div>
            </div>
          </div>

          <div class="stat-card" style="border-color: ${reports.length > 0 ? 'rgba(239, 68, 68, 0.3)' : 'var(--border)'};">
            <div class="stat-icon" style="background: rgba(239, 68, 68, 0.15); color: #f87171;">
              <i class="bi bi-shield-exclamation"></i>
            </div>
            <div>
              <div class="stat-val" style="color: ${reports.length > 0 ? '#f87171' : 'var(--text-primary)'};">${reports.length}</div>
              <div class="stat-label">Açık Şikayetler</div>
            </div>
          </div>
        </section>

        <!-- PUSH BİLDİRİM GÖNDERME KARTI -->
        <div class="content-card">
          <div class="card-header-custom" style="border-left: 4px solid var(--accent);">
            <div class="card-title">
              <i class="bi bi-broadcast" style="color: var(--accent);"></i>
              Anlık Uygulama Bildirimi Gönder (FCM Push)
            </div>
          </div>
          <div style="padding: 24px 28px;">
            <form method="POST" action="/admin/notifications/send?key=${key}" onsubmit="return confirm('Bildirimi göndermek istediğinize emin misiniz?');">
              <div style="display: grid; grid-template-columns: 1fr 1fr; gap: 20px; margin-bottom: 16px;">
                <div>
                  <label style="font-size: 13px; font-weight: 600; color: var(--text-secondary); margin-bottom: 8px; display: block;">Hedef Kitle</label>
                  <select name="targetUserId" class="form-control-custom">
                    <option value="ALL">📢 Tüm Kullanıcılar (Toplu Yayın)</option>
                    ${users.map((u: any) => `
                      <option value="${u.id}">
                        ${u.fullName} (@${u.username})${u.fcmToken ? '📱 [Cihaz Kayıtlı]' : '❌ [Token Yok]'}
                      </option>
                    `).join('')}
                  </select>
                </div>
                <div>
                  <label style="font-size: 13px; font-weight: 600; color: var(--text-secondary); margin-bottom: 8px; display: block;">Bildirim Başlığı</label>
                  <input type="text" name="title" class="form-control-custom" placeholder="Örn: Hafta Sonu Özel Etkinliği Başladı!" required>
                </div>
              </div>

              <div>
                <label style="font-size: 13px; font-weight: 600; color: var(--text-secondary); margin-bottom: 8px; display: block;">Bildirim İçeriği (Mesaj)</label>
                <textarea name="body" class="form-control-custom" placeholder="Kullanıcıların telefon ekranında göreceği detaylı mesaj metni..." required></textarea>
              </div>

              <div style="display: flex; justify-content: flex-end;">
                <button type="submit" class="btn-send-notif">
                  <i class="bi bi-send-fill"></i>
                  Bildirimi Hemen İlet
                </button>
              </div>
            </form>
          </div>
        </div>

        <!-- Şikayetler Tablosu -->
        <div class="content-card">
          <div class="card-header-custom" style="border-left: 4px solid var(--danger);">
            <div class="card-title">
              <i class="bi bi-flag-fill" style="color: var(--danger);"></i>
              Kullanıcı Şikayetleri
              <span class="badge-modern badge-banned">${reports.length} Adet</span>
            </div>
          </div>
          <div style="overflow-x: auto;">
            <table>
              <thead>
                <tr>
                  <th>Şikayet Edilen</th>
                  <th>Gerekçe / Detay</th>
                  <th>Bildiren</th>
                  <th>Tarih</th>
                  <th>Durum</th>
                  <th>İşlemler</th>
                </tr>
              </thead>
              <tbody>
                ${reports.length === 0 ? `
                  <tr>
                    <td colspan="6" style="text-align: center; padding: 40px; color: var(--text-muted);">
                      <i class="bi bi-check2-circle" style="font-size: 28px; color: var(--success); display: block; margin-bottom: 8px;"></i>
                      Harika! Bekleyen hiçbir kullanıcı şikayeti bulunmuyor.
                    </td>
                  </tr>
                ` : reports.map((r: any) => `
                  <tr>
                    <td>
                      <div class="user-meta">
                        <span class="user-name">${r.reported?.fullName || 'Bilinmiyor'}</span>
                        <span class="user-handle">@${r.reported?.username || '-'}</span>
                      </div>
                    </td>
                    <td>
                      <div class="reason-bubble">${r.reason || 'Sebep belirtilmemiş.'}</div>
                    </td>
                    <td>
                      <div class="user-meta">
                        <span class="user-name">${r.reporter?.fullName || 'Anonim'}</span>
                        <span class="user-handle">@${r.reporter?.username || '-'}</span>
                      </div>
                    </td>
                    <td style="color: var(--text-secondary); font-size: 13px;">
                      ${new Date(r.createdAt).toLocaleString('tr-TR')}
                    </td>
                    <td>
                      ${r.reported?.isBanned 
                        ? '<span class="badge-modern badge-banned"><i class="bi bi-slash-circle"></i> Yasaklı</span>' 
                        : '<span class="badge-modern badge-active"><i class="bi bi-check-circle"></i> Aktif</span>'}
                    </td>
                    <td>
                      <div class="action-group">
                        <form method="POST" action="/admin/reports/${r.id}/dismiss?key=${key}" onsubmit="return confirm('Bu şikayeti kapatmak istediğinize emin misiniz?');">
                          <button class="btn-action btn-free" title="Kapat">
                            <i class="bi bi-x-lg"></i> Kapat
                          </button>
                        </form>

                        <form method="POST" action="/admin/users/${r.reportedId}/toggle-ban?key=${key}" onsubmit="return confirm('Yasak durumunu değiştirmek istiyor musunuz?');">
                          <button class="btn-action ${r.reported?.isBanned ? 'btn-unban' : 'btn-ban'}">
                            <i class="bi ${r.reported?.isBanned ? 'bi-unlock' : 'bi-lock'}"></i>
                            ${r.reported?.isBanned ? 'Yasağı Kaldır' : 'Banla'}
                          </button>
                        </form>

                        <form method="POST" action="/admin/users/${r.reportedId}/delete?key=${key}" onsubmit="return confirm('Bu kullanıcı kalıcı olarak silinecektir!');">
                          <button class="btn-action btn-delete" title="Kullanıcıyı Sil">
                            <i class="bi bi-trash"></i>
                          </button>
                        </form>
                      </div>
                    </td>
                  </tr>
                `).join('')}
              </tbody>
            </table>
          </div>
        </div>

        <!-- Etkinlikler Tablosu -->
        <div class="content-card">
          <div class="card-header-custom" style="border-left: 4px solid var(--accent);">
            <div class="card-title">
              <i class="bi bi-calendar-event-fill" style="color: var(--accent);"></i>
              Mevcut Etkinlikler
              <span class="badge-modern badge-category">${events.length} Toplam</span>
            </div>
          </div>
          <div style="overflow-x: auto;">
            <table>
              <thead>
                <tr>
                  <th>Etkinlik Başlığı</th>
                  <th>Kategori</th>
                  <th>Organizatör</th>
                  <th>Katılımcı</th>
                  <th>Tarih</th>
                  <th>Durum</th>
                  <th>İşlem</th>
                </tr>
              </thead>
              <tbody>
                ${events.map((ev: any) => {
                  const participantCount = ev._count?.participants != null ? ev._count.participants : 0;
                  return `
                  <tr>
                    <td>
                      <div class="user-meta">
                        <span class="user-name">${ev.title}</span>
                        <span class="user-handle" style="font-family: monospace;">ID: ${ev.id.substring(0, 8)}...</span>
                      </div>
                    </td>
                    <td><span class="badge-modern badge-category">${ev.category}</span></td>
                    <td>${ev.host?.fullName || 'Bilinmiyor'}</td>
                    <td><strong>${participantCount}</strong> /${ev.maxGuests}</td>
                    <td style="color: var(--text-secondary); font-size: 13px;">${new Date(ev.eventDate).toLocaleString('tr-TR')}</td>
                    <td>
                      ${ev.isActive 
                        ? '<span class="badge-modern badge-active">Yayında</span>' 
                        : '<span class="badge-modern badge-free">Sonlandı</span>'}
                    </td>
                    <td>
                      <form method="POST" action="/admin/events/${ev.id}/delete?key=${key}" onsubmit="return confirm('Bu etkinliği silmek istediğinize emin misiniz?');">
                        <button class="btn-action btn-delete">
                          <i class="bi bi-trash"></i> Sil
                        </button>
                      </form>
                    </td>
                  </tr>
                `}).join('')}
              </tbody>
            </table>
          </div>
        </div>

        <!-- Kullanıcılar Tablosu -->
        <div class="content-card">
          <div class="card-header-custom" style="border-left: 4px solid var(--warning);">
            <div class="card-title">
              <i class="bi bi-people-fill" style="color: var(--warning);"></i>
              Kullanıcı Yönetimi (${users.length})
            </div>
            <input 
              type="text" 
              id="userSearchInput" 
              class="search-input" 
              placeholder="🔍 Ad, kullanıcı adı veya e-posta ile ara..."
              onkeyup="filterUsers()"
            >
          </div>
          <div style="overflow-x: auto;">
            <table id="usersTable">
              <thead>
                <tr>
                  <th>Kullanıcı</th>
                  <th>E-posta</th>
                  <th>Rol</th>
                  <th>Üyelik</th>
                  <th>Durum</th>
                  <th>Kayıt</th>
                  <th>İşlemler</th>
                </tr>
              </thead>
              <tbody>
                ${users.map((u: any) => {
                  const isPro = u.tier === 'PRO';
                  return `
                  <tr class="user-row">
                    <td>
                      <div class="user-meta">
                        <span class="user-name search-target">${u.fullName}</span>
                        <span class="user-handle search-target">@${u.username}</span>
                      </div>
                    </td>
                    <td class="search-target" style="color: var(--text-secondary);">${u.email}</td>
                    <td><span class="badge-modern badge-free">${u.role}</span></td>
                    <td>
                      ${isPro 
                        ? '<span class="badge-modern badge-pro"><i class="bi bi-star-fill"></i> PRO</span>' 
                        : '<span class="badge-modern badge-free">FREE</span>'}
                    </td>
                    <td>
                      ${u.isBanned 
                        ? '<span class="badge-modern badge-banned"><i class="bi bi-slash-circle"></i> Yasaklı</span>' 
                        : '<span class="badge-modern badge-active"><i class="bi bi-check-circle"></i> Aktif</span>'}
                    </td>
                    <td style="color: var(--text-secondary); font-size: 13px;">${new Date(u.createdAt).toLocaleDateString('tr-TR')}</td>
                    <td>
                      <div class="action-group">
                        <form method="POST" action="/admin/users/${u.id}/toggle-tier?key=${key}" onsubmit="return confirm('Kullanıcının üyelik seviyesini değiştirmek istediğinize emin misiniz?');">
                          <button class="btn-action ${isPro ? 'btn-free' : 'btn-pro'}">
                            <i class="bi ${isPro ? 'bi-arrow-down-circle' : 'bi-award-fill'}"></i>
                            ${isPro ? 'FREE Yap' : 'PRO Yap'}
                          </button>
                        </form>

                        <form method="POST" action="/admin/users/${u.id}/toggle-ban?key=${key}">
                          <button class="btn-action ${u.isBanned ? 'btn-unban' : 'btn-ban'}">
                            <i class="bi ${u.isBanned ? 'bi-unlock' : 'bi-lock'}"></i>
                            ${u.isBanned ? 'Aç' : 'Banla'}
                          </button>
                        </form>

                        <form method="POST" action="/admin/users/${u.id}/delete?key=${key}" onsubmit="return confirm('Bu kullanıcıyı ve tüm verilerini kalıcı olarak silmek istediğinizden emin misiniz?');">
                          <button class="btn-action btn-delete" title="Kullanıcıyı Sil">
                            <i class="bi bi-trash"></i>
                          </button>
                        </form>
                      </div>
                    </td>
                  </tr>
                `}).join('')}
              </tbody>
            </table>
          </div>
        </div>

        <script>
          function filterUsers() {
            const query = document.getElementById('userSearchInput').value.toLowerCase();
            const rows = document.querySelectorAll('.user-row');
            
            rows.forEach(row => {
              const targets = row.querySelectorAll('.search-target');
              let match = false;
              targets.forEach(t => {
                if (t.textContent.toLowerCase().includes(query)) {
                  match = true;
                }
              });
              row.style.display = match ? '' : 'none';
            });
          }
        </script>

      </body>
      </html>
    `);
  }

  // --- ANLIK PUSH BİLDİRİM GÖNDERME (DTO İLE DÜZELTİLDİ) ---
  @Post('notifications/send')
  async sendPushNotification(
    @Query('key') key: string,
    @Body() dto: SendNotificationDto,
    @Res() res: Response,
  ) {
    this.checkAuth(key);

    const { targetUserId, title, body } = dto;
    console.log('Admin Formdan Gelen İstek:', { targetUserId, title, body });

    try {
      if (title && body) {
        if (targetUserId === 'ALL') {
          const usersWithToken = await this.prisma.user.findMany({
            where: {
              fcmToken: { not: null },
              isBanned: false,
            } as any,
            select: { fcmToken: true } as any,
          });

          console.log(`Toplu bildirim gönderilecek token adedi: ${usersWithToken.length}`);

          for (const u of usersWithToken) {
            if ((u as any).fcmToken) {
              await this.firebaseService.sendNotification((u as any).fcmToken, title, body);
            }
          }
        } else {
          const targetUser: any = await this.prisma.user.findUnique({
            where: { id: targetUserId },
            select: { fcmToken: true } as any,
          });

          console.log(`Hedef kullanıcı token durumu:`, targetUser?.fcmToken ? 'Mevcut' : 'Yok');

          if (targetUser?.fcmToken) {
            await this.firebaseService.sendNotification(targetUser.fcmToken, title, body);
          }
        }
      }
    } catch (e) {
      console.error('Admin bildirim gönderme hatası:', e);
    }

    return res.redirect(`/admin?key=${key}`);
  }

  @Post('users/:id/toggle-tier')
  async toggleUserTier(
    @Param('id') id: string,
    @Query('key') key: string,
    @Res() res: Response,
  ) {
    this.checkAuth(key);
    try {
      const user = await this.prisma.user.findUnique({
        where: { id },
        include: {
          subscriptions: {
            where: { status: SubscriptionStatus.ACTIVE },
          },
        },
      });

      if (user) {
        const nextTier = user.tier === MembershipTier.PRO ? MembershipTier.FREE : MembershipTier.PRO;

        await this.prisma.user.update({
          where: { id },
          data: { tier: nextTier },
        });

        if (nextTier === MembershipTier.PRO) {
          const now = new Date();
          const oneYearLater = new Date();
          oneYearLater.setFullYear(now.getFullYear() + 1);

          await this.prisma.premiumSubscription.create({
            data: {
              userId: id,
              period: SubscriptionPeriod.YEARLY,
              status: SubscriptionStatus.ACTIVE,
              provider: 'admin_grant',
              providerTxId: `admin_${id}_${Date.now()}`,
              startDate: now,
              endDate: oneYearLater,
            },
          });
        } else {
          await this.prisma.premiumSubscription.updateMany({
            where: {
              userId: id,
              status: SubscriptionStatus.ACTIVE,
            },
            data: {
              status: SubscriptionStatus.CANCELED,
            },
          });
        }
      }
    } catch (e) {
      console.error('Kullanıcı üyelik seviyesi güncelleme hatası:', e);
    }
    return res.redirect(`/admin?key=${key}`);
  }

  @Post('reports/:id/dismiss')
  async dismissReport(@Param('id') id: string, @Query('key') key: string, @Res() res: Response) {
    this.checkAuth(key);
    try {
      await (this.prisma as any).report?.delete({ where: { id } });
    } catch (e) {
      console.error('Şikayet silme hatası:', e);
    }
    return res.redirect(`/admin?key=${key}`);
  }

  @Post('users/:id/toggle-ban')
  async toggleBanUser(
    @Param('id') id: string,
    @Query('key') key: string,
    @Res() res: Response,
  ) {
    this.checkAuth(key);
    try {
      const user = await this.prisma.user.findUnique({ where: { id } });
      if (user) {
        const nextStatus = !user.isBanned;
        await this.prisma.user.update({
          where: { id },
          data: { isBanned: nextStatus },
        });

        if (nextStatus) {
          try {
            const gatewayServer = (this as any).chatGateway?.server;
            if (gatewayServer) {
              gatewayServer.to(`user:${id}`).emit('force_logout', {
                message: 'Hesabınız yönetici tarafından askıya alındı.',
              });
              gatewayServer.in(`user:${id}`).disconnectSockets(true);
            }
          } catch (_) {}
        }
      }
    } catch (e) {
      console.error('Kullanıcı ban güncelleme hatası:', e);
    }
    return res.redirect(`/admin?key=${key}`);
  }

  @Post('events/:id/delete')
  async deleteEvent(@Param('id') id: string, @Query('key') key: string, @Res() res: Response) {
    this.checkAuth(key);
    try {
      await (this.prisma as any).eventParticipant?.deleteMany({ where: { eventId: id } });
      await this.prisma.event.delete({ where: { id } });
    } catch (e) {
      console.error('Silme hatası:', e);
    }
    return res.redirect(`/admin?key=${key}`);
  }

  @Post('users/:id/delete')
  async deleteUser(@Param('id') id: string, @Query('key') key: string, @Res() res: Response) {
    this.checkAuth(key);
    try {
      await this.prisma.user.delete({ where: { id } });
    } catch (e) {
      console.error('Kullanıcı silme hatası:', e);
    }
    return res.redirect(`/admin?key=${key}`);
  }
}
