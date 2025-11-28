import { KnowledgeBaseApi } from './api';

export interface FieldChoice {
  value: string;
  label: string;
}

export interface FieldDefinition {
  label: string;
  description: string;
  choices: FieldChoice[];
}

export interface FieldsResponse {
  fields: {
    team: FieldDefinition;
    domain: FieldDefinition;
    category: FieldDefinition;
    sourceType: FieldDefinition;
    workstream: FieldDefinition;
    collection: FieldDefinition;
  };
}

/**
 * Validation helper that fetches and caches field choices from the API
 */
export class FieldValidator {
  private fieldsCache: FieldsResponse | null = null;
  private api: KnowledgeBaseApi;

  constructor(api: KnowledgeBaseApi) {
    this.api = api;
  }

  /**
   * Get field definitions from API (cached)
   */
  async getFields(): Promise<FieldsResponse> {
    if (!this.fieldsCache) {
      this.fieldsCache = await this.api.getFields();
    }
    return this.fieldsCache as FieldsResponse;
  }

  /**
   * Get valid values for a specific field
   */
  async getValidValues(fieldName: keyof FieldsResponse['fields']): Promise<string[]> {
    const fields = await this.getFields();
    return fields.fields[fieldName].choices.map((choice) => choice.value);
  }

  /**
   * Validate a field value against API choices
   */
  async validateField(
    fieldName: keyof FieldsResponse['fields'],
    value: string
  ): Promise<{ valid: boolean; error?: string; validValues?: string[] }> {
    const validValues = await this.getValidValues(fieldName);

    if (!validValues.includes(value)) {
      return {
        valid: false,
        error: `Invalid ${fieldName}: "${value}"`,
        validValues,
      };
    }

    return { valid: true };
  }

  /**
   * Validate multiple fields at once
   */
  async validateFields(fields: {
    collection?: string;
    team?: string;
    domain?: string;
    category?: string;
    sourceType?: string;
    workstream?: string;
  }): Promise<{ valid: boolean; errors: string[] }> {
    const errors: string[] = [];

    // Validate each provided field
    if (fields.collection) {
      const result = await this.validateField('collection', fields.collection);
      if (!result.valid) {
        errors.push(
          `${result.error}\nValid collections: ${result.validValues?.join(', ')}`
        );
      }
    }

    if (fields.team) {
      const result = await this.validateField('team', fields.team);
      if (!result.valid) {
        errors.push(
          `${result.error}\nValid teams: ${result.validValues?.join(', ')}`
        );
      }
    }

    if (fields.domain) {
      const result = await this.validateField('domain', fields.domain);
      if (!result.valid) {
        errors.push(
          `${result.error}\nValid domains: ${result.validValues?.join(', ')}`
        );
      }
    }

    if (fields.category) {
      const result = await this.validateField('category', fields.category);
      if (!result.valid) {
        errors.push(
          `${result.error}\nValid categories: ${result.validValues?.join(', ')}`
        );
      }
    }

    if (fields.sourceType) {
      const result = await this.validateField('sourceType', fields.sourceType);
      if (!result.valid) {
        errors.push(
          `${result.error}\nValid source types: ${result.validValues?.join(', ')}`
        );
      }
    }

    if (fields.workstream) {
      const result = await this.validateField('workstream', fields.workstream);
      if (!result.valid) {
        errors.push(
          `${result.error}\nValid workstreams: ${result.validValues?.join(', ')}`
        );
      }
    }

    return {
      valid: errors.length === 0,
      errors,
    };
  }
}
