const axios = require('axios');

/**
 * Resolve the Python FastAPI AI service URL from environment variables.
 * Supports AI_SERVICE_URL or FASTAPI_URL, defaulting to http://127.0.0.1:8000.
 */
function getAiServiceUrl() {
  const raw = process.env.AI_SERVICE_URL || process.env.FASTAPI_URL || 'http://127.0.0.1:8000';
  // Both Node.js and FastAPI run on the same laptop; normalize localhost to IPv4 127.0.0.1
  // to avoid Windows dual-stack ::1 (IPv6) ECONNREFUSED issues.
  return raw.replace(/^http:\/\/localhost(?=[:/]|$)/i, 'http://127.0.0.1').replace(/\/+$/, '');
}

/**
 * Convert an Axios AI-service error into a safe HTTP status code & user-facing message
 * without leaking internal secrets or stack traces.
 */
function formatAiError(error, fallbackMessage = 'AI service request failed') {
  if (error.response) {
    const status = error.response.status || 502;
    const detail = error.response.data?.detail || error.response.data?.error || fallbackMessage;
    return {
      status: status >= 400 && status < 600 ? status : 502,
      message: typeof detail === 'string' ? detail : fallbackMessage,
    };
  }
  if (error.code === 'ECONNABORTED' || (error.message && error.message.toLowerCase().includes('timeout'))) {
    return {
      status: 504,
      message: 'AI service timed out while analyzing the request. Please try again.',
    };
  }
  if (error.code === 'ECONNREFUSED' || error.code === 'ENOTFOUND') {
    return {
      status: 503,
      message: `AI service at ${getAiServiceUrl()} is unreachable (${error.code}). Ensure FastAPI AI service is running.`,
    };
  }
  return {
    status: 502,
    message: error.message || fallbackMessage,
  };
}

async function _requestWithLocalhostIpv4Fallback(requestFn, endpointPath) {
  const baseUrl = getAiServiceUrl();
  try {
    return await requestFn(`${baseUrl}${endpointPath}`);
  } catch (error) {
    // On Windows dual-stack setups, `localhost` can resolve to ::1 while uvicorn listens on IPv4 127.0.0.1.
    if (error.code === 'ECONNREFUSED' && /^http:\/\/localhost(?=[:/]|$)/i.test(baseUrl)) {
      const ipv4Base = baseUrl.replace(/^http:\/\/localhost/i, 'http://127.0.0.1');
      return await requestFn(`${ipv4Base}${endpointPath}`);
    }
    throw error;
  }
}

async function postToAi(endpointPath, payload, timeoutMs = 45000) {
  const response = await _requestWithLocalhostIpv4Fallback(
    (url) => axios.post(url, payload, { timeout: timeoutMs }),
    endpointPath
  );
  return response.data;
}

async function getFromAi(endpointPath, params = {}, timeoutMs = 45000) {
  const response = await _requestWithLocalhostIpv4Fallback(
    (url) => axios.get(url, { params, timeout: timeoutMs }),
    endpointPath
  );
  return response.data;
}

module.exports = {
  getAiServiceUrl,
  formatAiError,
  postToAi,
  getFromAi,
};
