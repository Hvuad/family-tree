import nodemailer from 'nodemailer';

export interface Mail {
  to: string;
  subject: string;
  text: string;
  html: string;
}

/** Sends one email. */
export type Mailer = (mail: Mail) => Promise<void>;

/**
 * SMTP from the environment (see .env.example), or null when SMTP_HOST or
 * SMTP_USER is not set: then sign-up needs no email confirmation and
 * "forgot password" is off.
 */
export function smtpMailerFromEnv(env: NodeJS.ProcessEnv = process.env): Mailer | null {
  if (!env.SMTP_HOST || !env.SMTP_USER) return null;
  const transport = nodemailer.createTransport({
    host: env.SMTP_HOST,
    port: Number(env.SMTP_PORT) || 587,
    // 587: plain connection upgraded with STARTTLS; 465: TLS from the start.
    secure: env.SMTP_SECURE === 'true',
    requireTLS: env.SMTP_REQUIRE_TLS !== 'false',
    auth: { user: env.SMTP_USER, pass: env.SMTP_PASS ?? '' },
  });
  const from = env.SMTP_FROM || env.SMTP_USER;
  return async (m) => {
    await transport.sendMail({ from, to: m.to, subject: m.subject, text: m.text, html: m.html });
  };
}

/** Keeps mails in memory (tests). */
export function memoryMailer(): Mailer & { sent: Mail[] } {
  const sent: Mail[] = [];
  const send = (async (m: Mail) => {
    sent.push(m);
  }) as Mailer & { sent: Mail[] };
  send.sent = sent;
  return send;
}

// ---------------------------------------------------------------- content

const esc = (s: string) => s.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);

function layout(title: string, lines: string[], button: { label: string; url: string }, footer: string) {
  const html = `<!doctype html><html><body style="margin:0;background:#f3efe6;font-family:-apple-system,Segoe UI,Roboto,'Noto Sans Thai',sans-serif;color:#1f2a24">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0"><tr><td align="center" style="padding:32px 16px">
<table role="presentation" width="100%" style="max-width:520px;background:#ffffff;border-radius:18px;padding:28px" cellpadding="0" cellspacing="0">
<tr><td style="font-size:40px;text-align:center">🌳</td></tr>
<tr><td style="font-size:22px;font-weight:700;text-align:center;padding:6px 0 14px">${esc(title)}</td></tr>
${lines.map((l) => `<tr><td style="font-size:15px;line-height:1.6;padding:4px 0">${esc(l)}</td></tr>`).join('\n')}
<tr><td align="center" style="padding:22px 0">
<a href="${esc(button.url)}" style="display:inline-block;background:#0f2d1e;color:#ffffff;text-decoration:none;font-weight:700;padding:13px 26px;border-radius:12px">${esc(button.label)}</a>
</td></tr>
<tr><td style="font-size:12.5px;color:#6b746f;line-height:1.5">${esc(footer)}<br><a href="${esc(button.url)}" style="color:#2f7a55;word-break:break-all">${esc(button.url)}</a></td></tr>
</table></td></tr></table></body></html>`;
  const text = [title, '', ...lines, '', `${button.label}: ${button.url}`, '', footer].join('\n');
  return { html, text };
}

export function verifyEmailMail(to: string, name: string, url: string): Mail {
  const { html, text } = layout(
    'ยืนยันอีเมล · Confirm your email',
    [
      `สวัสดี ${name} ขอบคุณที่สมัคร My Family Clan กดปุ่มด้านล่างเพื่อยืนยันอีเมล แล้วกลับไปเข้าสู่ระบบในแอป`,
      `Hi ${name}, thanks for joining My Family Clan. Tap the button to confirm your email, then sign in in the app.`,
    ],
    { label: 'ยืนยันอีเมล · Confirm email', url },
    'ลิงก์ใช้ได้ 24 ชั่วโมง ถ้าคุณไม่ได้สมัคร ไม่ต้องทำอะไร · The link works for 24 hours. If you did not sign up, ignore this email.',
  );
  return { to, subject: 'ยืนยันอีเมล My Family Clan · Confirm your email', text, html };
}

export function resetPasswordMail(to: string, name: string, url: string): Mail {
  const { html, text } = layout(
    'ตั้งรหัสผ่านใหม่ · Reset your password',
    [
      `สวัสดี ${name} มีคนขอตั้งรหัสผ่านใหม่สำหรับบัญชีนี้ กดปุ่มด้านล่างเพื่อตั้งรหัสผ่านใหม่`,
      `Hi ${name}, someone asked to reset the password of this account. Tap the button to choose a new one.`,
    ],
    { label: 'ตั้งรหัสผ่านใหม่ · Reset password', url },
    'ลิงก์ใช้ได้ 1 ชั่วโมง ถ้าคุณไม่ได้ขอ ไม่ต้องทำอะไร รหัสผ่านเดิมยังใช้ได้ · The link works for 1 hour. If you did not ask, ignore this email: your password stays the same.',
  );
  return { to, subject: 'ตั้งรหัสผ่านใหม่ My Family Clan · Reset your password', text, html };
}
