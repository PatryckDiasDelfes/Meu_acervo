import { Database } from '../database/database.module.js';
import { Injectable, Logger, type OnModuleDestroy, type OnModuleInit } from '@nestjs/common';
import { productConfig } from '../config/product.js';

@Injectable()
export class LoanReminderWorker implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(LoanReminderWorker.name);
  private timer?: NodeJS.Timeout;
  private active = false;
  private pending?: Promise<void>;

  constructor(private readonly database: Database) {}

  onModuleInit() {
    if (!process.env.DATABASE_URL) return;
    this.active = true;
    this.poll();
    this.timer = setInterval(() => this.poll(), 60_000);
    this.timer.unref();
  }

  async onModuleDestroy() {
    this.active = false;
    if (this.timer) clearInterval(this.timer);
    await this.pending;
  }

  private poll() {
    if (!this.active || this.pending) return;
    this.pending = this.database.asUser('00000000-0000-0000-0000-000000000000', async db => {
      await db.query('select notifications.enqueue_overdue_loan_events($1)',
        [productConfig().loanReminderDelayHours]);
    }).catch(() => {
      this.logger.warn('Falha ao processar lembretes de empréstimo.');
    }).finally(() => {
      this.pending = undefined;
    });
  }
}
