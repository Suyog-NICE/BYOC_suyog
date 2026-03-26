import axios, { AxiosError, AxiosInstance } from 'axios';
import https from 'https';
import { randomUUID } from 'crypto';
import { generateJwtToken, getApiBaseUrl } from './auth';

export interface KnowledgeEntry {
  id?: string;
  collection?: string;
  description: string;
  content: string;
  team?: string;
  domain?: string;
  category?: string;
  workstream?: string;
  sourceType?: string;
  sourceUrl?: string;
  repository?: string;
  expiresAt?: string;
  isVerified?: boolean;
  isVerifiedUntil?: string | null;
  verifiedBy?: string;
  verifiedAt?: string;
  rejectedBy?: string;
  rejectedAt?: string;
  rejectionReason?: string;
  createdBy?: string;
  createdAt?: string;
  updatedAt?: string;
}

export interface ListOptions {
  collection?: string;
  search?: string;
  limit?: number;
  offset?: number;
  team?: string;
  domain?: string;
  category?: string;
  workstream?: string;
  sourceType?: string;
  onlyVerified?: boolean;
}

export interface ApiResponse<T> {
  data: T;
  status: number;
}

export interface ValidationError {
  field: string;
  message: string;
}

export interface ApiError {
  message: string;
  errors?: ValidationError[];
  statusCode?: number;
}

export interface UpsertResponse {
  success: boolean;
  id: string;
  data: KnowledgeEntry;
}

/**
 * API client for dx-knowledge-base
 */
export class KnowledgeBaseApi {
  private client: AxiosInstance;
  private debug: boolean;

  constructor(debug: boolean = false, insecure: boolean = false) {
    this.debug = debug;
    const baseURL = getApiBaseUrl();
    const token = generateJwtToken();

    // Create HTTPS agent with SSL verification disabled if insecure mode is enabled
    const httpsAgent = insecure
      ? new https.Agent({
          rejectUnauthorized: false,
        })
      : undefined;

    this.client = axios.create({
      baseURL: `${baseURL}/api/v1`,
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`,
      },
      timeout: 30000,
      httpsAgent,
    });

    if (insecure && this.debug) {
      console.log('⚠️  SSL verification disabled (insecure mode)\n');
    }

    // Add debug interceptors if debug mode is enabled
    if (this.debug) {
      this.setupDebugInterceptors();
    }

    // Always add 500 error logging interceptor (even without debug mode)
    this.setup500ErrorInterceptor();
  }

  /**
   * Setup request/response interceptors for debug logging
   */
  private setupDebugInterceptors(): void {
    // Request interceptor
    this.client.interceptors.request.use(
      (config) => {
        console.log('\n🔵 HTTP Request:');
        console.log(`  Method: ${config.method?.toUpperCase()}`);
        console.log(`  URL: ${config.baseURL}${config.url}`);
        if (config.params && Object.keys(config.params).length > 0) {
          console.log('  Query Params:', JSON.stringify(config.params, null, 2));
        }
        if (config.headers) {
          const headers: Record<string, any> = {};
          // Show headers but mask the Authorization token
          Object.entries(config.headers).forEach(([key, value]) => {
            if (key.toLowerCase() === 'authorization' && typeof value === 'string') {
              headers[key] = value.substring(0, 20) + '...[masked]';
            } else {
              headers[key] = value;
            }
          });
          console.log('  Headers:', JSON.stringify(headers, null, 2));
        }
        if (config.data) {
          console.log('  Body:', JSON.stringify(config.data, null, 2));
        }
        console.log('');
        return config;
      },
      (error) => {
        console.error('🔴 Request Error:', error.message);
        return Promise.reject(error);
      }
    );

    // Response interceptor
    this.client.interceptors.response.use(
      (response) => {
        console.log('🟢 HTTP Response:');
        console.log(`  Status: ${response.status} ${response.statusText}`);
        console.log(`  URL: ${response.config.url}`);
        if (response.headers) {
          console.log('  Headers:', JSON.stringify(response.headers, null, 2));
        }
        console.log('  Body:', JSON.stringify(response.data, null, 2));
        console.log('');
        return response;
      },
      (error) => {
        if (error.response) {
          console.error('🔴 HTTP Error Response:');
          console.error(`  Status: ${error.response.status} ${error.response.statusText}`);
          console.error(`  URL: ${error.config?.url}`);
          const traceId = error.response.headers?.['x-trace-id'] || error.response.headers?.['X-Trace-ID'];
          if (traceId) {
            console.error(`  Trace ID: ${traceId}`);
          }
          if (error.response.data) {
            console.error('  Body:', JSON.stringify(error.response.data, null, 2));
          }
          console.error('');
        } else if (error.request) {
          console.error('🔴 No Response Received:');
          console.error('  Request was made but no response received');
          console.error('');
        } else {
          console.error('🔴 Request Setup Error:', error.message);
          console.error('');
        }
        return Promise.reject(error);
      }
    );
  }

  /**
   * Setup interceptor to log 500 errors even without debug mode
   */
  private setup500ErrorInterceptor(): void {
    this.client.interceptors.response.use(
      undefined, // Don't intercept successful responses
      (error) => {
        if (axios.isAxiosError(error) && error.response) {
          const status = error.response.status;

          // Log 500+ errors even without debug mode
          if (status >= 500 && !this.debug) {
            // First, show clean error summary
            console.error('\n🔴 Server Error:');

            if (error.response.data) {
              const data = error.response.data;
              const isHtml = error.response.headers['content-type']?.includes('text/html');

              if (isHtml) {
                const bodyString = typeof data === 'string' ? data : String(data);
                const trimmed = bodyString.length > 200 ? bodyString.substring(0, 200) + '...' : bodyString;
                console.error(`   ${trimmed}\n`);
              } else if (typeof data === 'object') {
                const errorMsg = data.message || data.error || data.detail || 'Unknown server error';
                console.error(`   ${errorMsg}\n`);

                if (data.violations && Array.isArray(data.violations)) {
                  console.error('   Validation Errors:');
                  data.violations.forEach((v: any) => {
                    console.error(`     • ${v.field}: ${v.message}`);
                  });
                  console.error('');
                } else if (data.errors && Array.isArray(data.errors)) {
                  console.error('   Validation Errors:');
                  data.errors.forEach((e: any) => {
                    console.error(`     • ${e.field || 'unknown'}: ${e.message || String(e)}`);
                  });
                  console.error('');
                }
              } else {
                const bodyString = String(data);
                const trimmed = bodyString.length > 200 ? bodyString.substring(0, 200) + '...' : bodyString;
                console.error(`   ${trimmed}\n`);
              }
            } else {
              console.error(`   HTTP ${status} ${error.response.statusText}\n`);
            }

            // Show trace ID for correlating with server logs
            const traceId = error.response.headers['x-trace-id'] || error.response.headers['X-Trace-ID'];
            if (traceId) {
              console.error(`Trace ID: ${traceId}\n`);
            }

            // Then show request details for debugging
            console.error('Request Details:');
            console.error(`   ${error.config?.method?.toUpperCase()} ${error.config?.baseURL}${error.config?.url}`);

            if (error.config?.params && Object.keys(error.config.params).length > 0) {
              console.error('   Params:', JSON.stringify(error.config.params));
            }

            if (error.config?.data) {
              const dataStr = JSON.stringify(error.config.data);
              const trimmed = dataStr.length > 200 ? dataStr.substring(0, 200) + '...' : dataStr;
              console.error('   Body:', trimmed);
            }

            console.error('\nTip: Use --debug flag for full HTTP request/response details\n');
          }
        }

        return Promise.reject(error);
      }
    );
  }

  /**
   * List knowledge entries with optional filters
   */
  async list(options: ListOptions = {}): Promise<KnowledgeEntry[]> {
    try {
      const params: Record<string, string | number | boolean> = {};

      if (options.search) params.search = options.search;
      if (options.limit !== undefined) params.limit = options.limit;
      if (options.offset !== undefined) params.offset = options.offset;
      if (options.team) params.team = options.team;
      if (options.domain) params.domain = options.domain;
      if (options.category) params.category = options.category;
      if (options.workstream) params.workstream = options.workstream;
      if (options.sourceType) params.sourceType = options.sourceType;
      if (options.onlyVerified !== undefined) params.onlyVerified = options.onlyVerified;

      const collection = options.collection || 'learnings';
      const url = `/knowledge/${collection}`;

      const response = await this.client.get<{ data: KnowledgeEntry[] }>(url, { params });
      return response.data.data;
    } catch (error) {
      throw this.handleError(error);
    }
  }

  /**
   * Get a single knowledge entry by ID
   */
  async get(id: string, collection: string = 'learnings'): Promise<KnowledgeEntry> {
    try {
      const response = await this.client.get<KnowledgeEntry>(`/knowledge/${collection}/${id}`);
      return response.data;
    } catch (error) {
      throw this.handleError(error);
    }
  }

  /**
   * Create or update a knowledge entry
   */
  async put(entry: KnowledgeEntry): Promise<KnowledgeEntry> {
    try {
      const response = await this.client.put<UpsertResponse>(
        `/knowledge/${entry.collection}`,
        entry
      );
      return response.data.data;
    } catch (error) {
      throw this.handleError(error);
    }
  }

  /**
   * Delete a knowledge entry by ID
   */
  async delete(id: string, collection: string = 'learnings'): Promise<void> {
    try {
      await this.client.delete(`/knowledge/${collection}/${id}`);
    } catch (error) {
      throw this.handleError(error);
    }
  }

  /**
   * Verify a knowledge entry
   */
  async verify(id: string, collection: string = 'learnings', isVerifiedUntil?: string): Promise<KnowledgeEntry> {
    try {
      // Use +00:00 timezone format (not Z) and no milliseconds — API requires this exact format
      const expiryDate = new Date(Date.now() + 365 * 24 * 3600 * 1000);
      const defaultExpiry = expiryDate.toISOString().replace(/\.\d{3}Z$/, '+00:00');
      const response = await this.client.put<any>(
        `/knowledge/${collection}/verification`,
        {
          id,
          isVerifiedUntil: isVerifiedUntil || defaultExpiry,
        }
      );
      // API returns { success, id, data: { ...entry } }
      return response.data?.data || response.data;
    } catch (error) {
      throw this.handleError(error);
    }
  }

  /**
   * Reject a knowledge entry
   */
  async reject(id: string, reason: string, collection: string = 'learnings'): Promise<KnowledgeEntry> {
    try {
      const response = await this.client.delete<any>(
        `/knowledge/${collection}/verification`,
        {
          data: { id, reason },
        }
      );
      // API returns { success, id, data: { ...entry } }
      return response.data?.data || response.data;
    } catch (error) {
      throw this.handleError(error);
    }
  }

  /**
   * Get available field choices for forms
   */
  async getFields(): Promise<any> {
    try {
      const response = await this.client.get('/knowledge-fields');
      return response.data;
    } catch (error) {
      throw this.handleError(error);
    }
  }

  /**
   * List available collections
   */
  async listCollections(): Promise<string[]> {
    try {
      const response = await this.client.get<{ collections: Array<{ name: string; id: string; metadata: any }> }>('/knowledge/collections');
      // Extract just the collection names
      return response.data.collections.map((c) => c.name);
    } catch (error) {
      throw this.handleError(error);
    }
  }

  /**
   * Handle API errors and format them for display
   */
  private handleError(error: unknown): ApiError {
    if (axios.isAxiosError(error)) {
      const axiosError = error as AxiosError<any>;

      if (axiosError.response) {
        const data = axiosError.response.data;

        // Handle validation errors with "errors" array format
        if (data.errors && Array.isArray(data.errors)) {
          return {
            message: data.message || 'Validation failed',
            errors: data.errors,
            statusCode: axiosError.response.status,
          };
        }

        // Handle validation errors with "violations" array format (dx-knowledge-base API)
        // Format: { error: "...", violations: [{ field: "...", message: "..." }] }
        if (data.violations && Array.isArray(data.violations)) {
          return {
            message: data.error || data.message || 'Validation failed',
            errors: data.violations.map((v: any) => ({
              field: v.field || 'unknown',
              message: v.message || String(v),
            })),
            statusCode: axiosError.response.status,
          };
        }

        // Handle general API errors
        return {
          message: data.message || data.error || data.detail || axiosError.message,
          statusCode: axiosError.response.status,
        };
      }

      if (axiosError.request) {
        return {
          message: 'No response from server. Please check your connection and API URL.',
        };
      }
    }

    if (error instanceof Error) {
      return {
        message: error.message,
      };
    }

    return {
      message: 'An unknown error occurred',
    };
  }
}
