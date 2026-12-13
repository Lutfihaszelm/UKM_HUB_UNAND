const fs = require('fs');
const path = require('path');

const INCREMENTAL_FILES = ['fcm.sql', 'avatar.sql'];

function incrementalSql() {
  return INCREMENTAL_FILES.map((file) =>
    fs.readFileSync(path.resolve(__dirname, file), 'utf8')
  ).join('\n');
}

async function applyIncrementalMigrations(client) {
  await client.query(incrementalSql());
}

module.exports = { INCREMENTAL_FILES, incrementalSql, applyIncrementalMigrations };
