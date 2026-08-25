const express = require('express');

const stubRouter = (routeName, phase) => {
  const router = express.Router();
  router.all('*', (req, res) => {
    res.status(501).json({
      success: false,
      route: routeName,
      message: `Not implemented yet — ${phase}`,
    });
  });
  return router;
};

module.exports = stubRouter;
