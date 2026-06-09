const db = require('.\backend\family_hub.db');

const users = db.prepare("SELECT * FROM users").all();

console.log(users);