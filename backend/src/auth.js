const jwt = require('jsonwebtoken');

function requireAdmin(req, res, next) {
  const header = req.get('authorization') || '';
  const token = header.startsWith('Bearer ') ? header.slice(7) : '';
  if (!token) return res.status(401).json({ error: '需要管理员登录' });
  try {
    const payload = jwt.verify(token, process.env.JWT_SECRET);
    if (payload.role !== 'admin') return res.status(403).json({ error: '权限不足' });
    req.admin = payload;
    return next();
  } catch {
    return res.status(401).json({ error: '登录凭证无效或已过期' });
  }
}

module.exports = { requireAdmin };
