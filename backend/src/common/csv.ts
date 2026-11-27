import type { Response } from 'express';

type Cell = string | number | boolean | null | undefined;

/**
 * RFC 4180 CSV. Cells that a spreadsheet would run as a formula (=, +, -, @,
 * tab, CR) are prefixed with an apostrophe so exported user data can't inject
 * formulas.
 */
export function toCsv(header: string[], rows: Cell[][]): string {
  const esc = (v: Cell): string => {
    let s = v == null ? '' : String(v);
    if (/^[=+\-@\t\r]/.test(s)) s = `'${s}`;
    return /[",\r\n]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
  };
  return [header, ...rows].map((r) => r.map(esc).join(',')).join('\r\n') + '\r\n';
}

export function sendCsv(res: Response, baseName: string, csv: string): void {
  const stamp = new Date().toISOString().slice(0, 10);
  res.setHeader('Content-Type', 'text/csv; charset=utf-8');
  res.setHeader('Content-Disposition', `attachment; filename="${baseName}-${stamp}.csv"`);
  res.setHeader('Cache-Control', 'no-store');
  // BOM so Excel opens UTF-8 (Tamil names) correctly.
  res.send('﻿' + csv);
}
