const app = require('./app');
const env = require('./config/env');
const { startPushSender } = require('./modules/notifications/push');

app.listen(env.port, '0.0.0.0', () => {
  console.log(
    `[UKM Hub API] Server berjalan di http://localhost:${env.port}/api/v1 (Emulator Android: http://10.0.2.2:${env.port}/api/v1)`
  );
});

startPushSender();
