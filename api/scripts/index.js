const core = require('../../lib/core');
module.exports = async (req, res) => {
	try { await core.handleApi(req, res); }
	catch (e) {
		if (!res.writableEnded) {
			res.writeHead(500, { 'Content-Type': 'application/json' });
			res.end(JSON.stringify({ error: String((e && e.message) || e) }));
		}
	}
};
