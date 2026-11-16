import { Knex } from 'knex';

/**
 * Student Connect chat moved to the generic chat module, so a report's
 * message_id now points at chat_messages. Message ids were preserved when
 * the history was copied (20240088), so existing reports stay valid; any id
 * that somehow has no counterpart is cleared rather than blocking the FK.
 */
export async function up(knex: Knex): Promise<void> {
  await knex.raw('ALTER TABLE student_reports DROP CONSTRAINT IF EXISTS student_reports_message_id_foreign');
  await knex.raw(`
    UPDATE student_reports SET message_id = NULL
    WHERE message_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM chat_messages m WHERE m.id = student_reports.message_id)
  `);
  await knex.raw(`
    ALTER TABLE student_reports
    ADD CONSTRAINT student_reports_message_id_foreign
    FOREIGN KEY (message_id) REFERENCES chat_messages(id) ON DELETE SET NULL
  `);
}

export async function down(knex: Knex): Promise<void> {
  await knex.raw('ALTER TABLE student_reports DROP CONSTRAINT IF EXISTS student_reports_message_id_foreign');
  await knex.raw(`
    UPDATE student_reports SET message_id = NULL
    WHERE message_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM student_chat_messages m WHERE m.id = student_reports.message_id)
  `);
  await knex.raw(`
    ALTER TABLE student_reports
    ADD CONSTRAINT student_reports_message_id_foreign
    FOREIGN KEY (message_id) REFERENCES student_chat_messages(id) ON DELETE SET NULL
  `);
}
