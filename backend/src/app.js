const express = require('express');
const cors = require('cors');
const env = require('./config/env');
const db = require('./config/db');
const { Errors } = require('./utils/errors');
const { asyncHandler, sendData } = require('./utils/response');
const errorMiddleware = require('./middlewares/error.middleware');

const { authRouter } = require('./modules/auth/auth.routes');
const { ukmRouter } = require('./modules/ukm/ukm.routes');
const { postsRouter } = require('./modules/posts/posts.routes');
const {
  interactionsRouter,
} = require('./modules/interactions/interactions.routes');
const { oprecRouter } = require('./modules/oprec/oprec.routes');
const {
  notificationsRouter,
} = require('./modules/notifications/notifications.routes');
const { adminRouter } = require('./modules/admin/admin.routes');

const app = express();

app.set('trust proxy', 1);

app.use(cors());
app.use(express.json({ limit: '1mb' }));
app.use(express.urlencoded({ extended: true, limit: '1mb' }));

app.use(
  '/uploads/public',
  express.static(env.uploadsPublicDir, {
    setHeaders: (res) => res.setHeader('X-Content-Type-Options', 'nosniff'),
  })
);

app.get(
  '/api/v1/health',
  asyncHandler(async (_req, res) => {
    const result = await db.query('SELECT now() AS server_time');
    return sendData(res, {
      status: 'ok',
      service: 'ukm-hub-unand-api',
      server_time: result.rows[0].server_time,
    });
  })
);

app.use('/api/v1', authRouter);
app.use('/api/v1', ukmRouter);
app.use('/api/v1', postsRouter);
app.use('/api/v1', interactionsRouter);
app.use('/api/v1', oprecRouter);
app.use('/api/v1', notificationsRouter);
app.use('/api/v1', adminRouter);

app.use((_req, _res, next) => {
  next(Errors.notFound('Endpoint tidak ditemukan.'));
});

app.use(errorMiddleware);

module.exports = app;
