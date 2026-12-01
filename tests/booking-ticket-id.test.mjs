import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import test from 'node:test';

const schema = await readFile(new URL('../schema.sql', import.meta.url), 'utf8');
const dashboard = await readFile(new URL('../dashboard-user.html', import.meta.url), 'utf8');

test('ticket generation uses an RLS-independent sequence', () => {
  const functionMatch = schema.match(/create or replace function generate_ticket_id\(\)[\s\S]*?\n\$\$;/i);

  assert.ok(functionMatch, 'generate_ticket_id() must exist');
  assert.match(schema, /create sequence if not exists public\.booking_ticket_id_seq/i);
  assert.match(functionMatch[0], /security definer/i);
  assert.match(functionMatch[0], /nextval\s*\(\s*'public\.booking_ticket_id_seq'::regclass\s*\)/i);
  assert.doesNotMatch(functionMatch[0], /max\s*\(/i);
});

test('booking submit leaves ticket_id generation to the database', () => {
  const payloadMatch = dashboard.match(/const newBooking = \{([\s\S]*?)\n\s*\};/);

  assert.ok(payloadMatch, 'new booking payload must exist');
  assert.doesNotMatch(payloadMatch[1], /\bticket_id\s*:/);
  assert.match(dashboard, /\.insert\(\[newBooking\]\)\s*\.select\(\)\s*\.single\(\)/);
});

test('proposal upload occurs before booking insert', () => {
  const uploadIndex = dashboard.indexOf('.upload(fileName, file');
  const insertIndex = dashboard.indexOf('.insert([newBooking])');

  assert.ok(uploadIndex >= 0, 'proposal upload must exist');
  assert.ok(insertIndex > uploadIndex, 'booking insert must follow proposal upload');
});
