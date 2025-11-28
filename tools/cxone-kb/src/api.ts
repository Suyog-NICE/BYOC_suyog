import axios, { AxiosError, AxiosInstance } from 'axios';
import { generateJwtToken, getApiBaseUrl } from './auth';

export interface KnowledgeEntry {
  id?: string;
  collection: string;
  description: string;
  content: string;
  team?: string;
  domain?: string;
  category?: string;
  workstream?: string;
  sourceType?: string;
  sourceUrl?: string;
  expiresAt?: string;
  isVerified?: boolean;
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

/**
 * API client for dx-knowledge-base
 */
export class KnowledgeBaseApi {
  private client: AxiosInstance;

  constructor() {
    const baseURL = getApiBaseUrl();
    const token = generateJwtToken();

    this.client = axios.create({
      baseURL: `${baseURL}/api/v1`,
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`,
      },
      timeout: 30000,
    });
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

      const url = options.collection
        ? `/knowledge/collections/${options.collection}`
        : '/knowledge';

      const response = await this.client.get<KnowledgeEntry[]>(url, { params });
      return response.data;
    } catch (error) {
      throw this.handleError(error);
    }
  }

  /**
   * Get a single knowledge entry by ID
   */
  async get(id: string): Promise<KnowledgeEntry> {
    try {
      const response = await this.client.get<KnowledgeEntry>(`/knowledge/${id}`);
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
      const response = await this.client.put<KnowledgeEntry>('/knowledge', entry);
      return response.data;
    } catch (error) {
      throw this.handleError(error);
    }
  }

  /**
   * Delete a knowledge entry by ID
   */
  async delete(id: string): Promise<void> {
    try {
      await this.client.delete(`/knowledge/${id}`);
    } catch (error) {
      throw this.handleError(error);
    }
  }

  /**
   * Verify a knowledge entry
   */
  async verify(id: string): Promise<KnowledgeEntry> {
    try {
      const response = await this.client.put<KnowledgeEntry>(
        `/knowledge/${id}/verification`,
        {}
      );
      return response.data;
    } catch (error) {
      throw this.handleError(error);
    }
  }

  /**
   * Reject a knowledge entry
   */
  async reject(id: string, reason: string): Promise<KnowledgeEntry> {
    try {
      const response = await this.client.delete<KnowledgeEntry>(
        `/knowledge/${id}/verification`,
        {
          data: { reason },
        }
      );
      return response.data;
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
      const response = await this.client.get<string[]>('/knowledge/collections');
      return response.data;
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

        // Handle validation errors
        if (data.errors && Array.isArray(data.errors)) {
          return {
            message: data.message || 'Validation failed',
            errors: data.errors,
            statusCode: axiosError.response.status,
          };
        }

        // Handle general API errors
        return {
          message: data.message || data.error || axiosError.message,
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
