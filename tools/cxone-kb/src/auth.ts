import jwt from 'jsonwebtoken';
import { execSync } from 'child_process';

/**
 * Try to get GitHub token from gh CLI
 * Returns null if gh is not available or not authenticated
 */
function tryGetGitHubTokenFromCli(): string | null {
  try {
    const token = execSync('gh auth token', { encoding: 'utf-8', stdio: ['pipe', 'pipe', 'pipe'] }).trim();
    return token || null;
  } catch (error) {
    // gh CLI not available or not authenticated
    return null;
  }
}

/**
 * Generate JWT token for dx-knowledge-base API authentication
 *
 * If JWT_TOKEN environment variable is set, uses it directly.
 * Otherwise, generates a JWT token signed with the JWT_SECRET and includes
 * the GitHub token in the payload for authentication.
 *
 * Token resolution order:
 * 1. JWT_TOKEN env var (pre-generated token)
 * 2. GITHUB_TOKEN or REACT_APP_GITHUB_API_TOKEN env vars
 * 3. gh CLI (local convenience: `gh auth token`)
 */
export function generateJwtToken(): string {
  // Check if pre-generated JWT token is provided
  const preGeneratedToken = process.env.JWT_TOKEN;
  if (preGeneratedToken) {
    return preGeneratedToken;
  }

  // Otherwise generate token from GITHUB_TOKEN and JWT_SECRET
  let githubToken = process.env.GITHUB_TOKEN || process.env.REACT_APP_GITHUB_API_TOKEN;

  // Try gh CLI as fallback (local convenience)
  if (!githubToken) {
    githubToken = tryGetGitHubTokenFromCli() || undefined;
  }

  const jwtSecret = process.env.JWT_SECRET || process.env.DX_CLAUDE_JENKINS_DASHBOARD_JWT_SECRET;

  if (!githubToken) {
    throw new Error(
      'GitHub token not found. Please set GITHUB_TOKEN environment variable or authenticate with `gh auth login`.'
    );
  }

  if (!jwtSecret) {
    throw new Error('JWT_SECRET environment variable not found. Please set JWT_SECRET or DX_CLAUDE_JENKINS_DASHBOARD_JWT_SECRET (for CI).');
  }

  // Create JWT payload with GitHub token
  // Must match the structure expected by dx-knowledge-base API:
  // {"githubAccessToken": "...", "onBehalfOfUser": "..."} (optional)
  const payload: { githubAccessToken: string; onBehalfOfUser?: string } = {
    githubAccessToken: githubToken,
  };

  // Add onBehalfOfUser for GitHub App token authentication (CI environment)
  const onBehalfOfUser = process.env.DX_CLAUDE_ON_BEHALF_OF_USER;
  if (onBehalfOfUser) {
    payload.onBehalfOfUser = onBehalfOfUser;
  }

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
