import jwt from 'jsonwebtoken';

/**
 * Generate JWT token for dx-knowledge-base API authentication
 *
 * If JWT_TOKEN environment variable is set, uses it directly.
 * Otherwise, generates a JWT token signed with the JWT_SECRET and includes
 * the GitHub token in the payload for authentication.
 */
export function generateJwtToken(): string {
  // Check if pre-generated JWT token is provided
  const preGeneratedToken = process.env.JWT_TOKEN;
  if (preGeneratedToken) {
    return preGeneratedToken;
  }

  // Otherwise generate token from GITHUB_TOKEN and JWT_SECRET
  const githubToken = process.env.GITHUB_TOKEN || process.env.REACT_APP_GITHUB_API_TOKEN;
  const jwtSecret = process.env.JWT_SECRET || process.env.DX_CLAUDE_JENKINS_DASHBOARD_JWT_SECRET;

  if (!githubToken) {
    throw new Error(
      'GitHub token not found. Please set GITHUB_TOKEN or REACT_APP_GITHUB_API_TOKEN environment variable.'
    );
  }

  if (!jwtSecret) {
    throw new Error('JWT_SECRET environment variable not found. Please set JWT_SECRET or DX_CLAUDE_JENKINS_DASHBOARD_JWT_SECRET (for CI).');
  }

  // Create JWT payload with GitHub token
  // Must match the structure expected by dx-knowledge-base API:
  // {"githubAccessToken": "..."}
  const payload = {
    githubAccessToken: githubToken,
  };

  // Sign the token with the secret using HS256 algorithm
  const token = jwt.sign(payload, jwtSecret, {
    algorithm: 'HS256',
  });

  return token;
}

/**
 * Get the API base URL from environment or use default QA URL
 */
export function getApiBaseUrl(): string {
  return (
    process.env.DX_KNOWLEDGE_BASE_URL ||
    process.env.DX_CLAUDE_KNOWLEDGE_BASE_URL ||
    'https://dx-knowledge-base-eu1-qa.brandembassy.com'
  );
}
