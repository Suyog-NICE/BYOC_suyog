---
name: "Office: Change User Password"
description: "Change user password in Office environments using Chrome DevTools MCP, with support for all Digital environments"
when_to_use: "When you need to change a user's password in any Office environment (DEV, TEST, STAGING, PROD, etc.)"
allowed-tools: "mcp__chrome-devtools__*, WebFetch, AskUserQuestion"
---

# Task: Change User Password in Office Environments

This skill guides you through changing a user's password in Office environments across all Digital infrastructure.

## Step 1: Fetch Environment URLs

First, fetch the list of environments from GitHub:
https://github.com/BrandEmbassy/developers-manifest/blob/master/devops/environments.yml

For each environment in the YAML file, extract the "office" URL from the "links" section. Create a list of all available environments with their office URLs.

## Step 2: Gather Required Information

Ask the user for the following information:
1. **Which environment** to use (from the list fetched in Step 1)
2. **Login credentials** for authentication:
   - Email (for login)
   - Password (for login)
3. **Target user information**:
   - Email of the user whose password will be changed
   - Name of the user (for verification)
4. **New password** to set for the target user

## Step 3: Perform Password Change

Using Chrome DevTools MCP, perform the following steps:

### 3.1 Login
1. Open the environment's office URL and navigate to `/system/auth`
2. Fill in the login form with provided credentials
3. Click the "Login" button

### 3.2 Navigate to Employees Page
1. Use `navigate_page` tool to go to `/employees` endpoint
2. **CRITICAL**: Never use `take_snapshot` or `click` or `wait_for` on the /employees page, as it contains a large table that would fill the context window

### 3.3 Find Target User (JavaScript Only)
Use `evaluate_script` to find the target user's row in the table:

```javascript
() => {
  const rows = document.querySelectorAll('tr');
  for (const row of rows) {
    const cells = row.querySelectorAll('td');
    if (cells.length > 0 && cells[0].textContent.trim() === 'TARGET_USER_EMAIL') {
      const editLink = row.querySelector('a.bttn.edit');
      if (editLink) {
        return editLink.getAttribute('href');
      }
    }
  }
  return null;
}
```

This will return the edit URL in format: `/employees/index/user-form/id/USER_ID/`
Extract the USER_ID from this URL - you'll need it for step 3.5.

### 3.4 Verify User Identity
1. Navigate to the edit URL obtained in step 3.3
2. Use JavaScript to verify the user's name matches:

```javascript
() => {
  const nameInput = document.querySelector('input[name="name"]');
  const surnameInput = document.querySelector('input[name="surname"]');
  return {
    name: nameInput ? nameInput.value : null,
    surname: surnameInput ? surnameInput.value : null
  };
}
```

3. Confirm the name and surname match the expected target user

### 3.5 Change Password
1. Navigate to `/employees/index/change-password/id/USER_ID/` (using the USER_ID from step 3.3)
2. Use JavaScript to fill and submit the password form:

```javascript
() => {
  const passwordInput = document.querySelector('input[name="password"]');
  if (passwordInput) {
    passwordInput.value = 'NEW_PASSWORD_HERE';
    const form = passwordInput.closest('form');
    if (form) {
      form.submit();
      return 'Form submitted';
    }
  }
  return 'Failed to submit';
}
```

### 3.6 Verify Success
After the form submission (wait 2 seconds for redirect), check for success message using JavaScript:

```javascript
() => {
  const allDivs = document.querySelectorAll('div');
  for (const div of allDivs) {
    if (div.innerText.includes('Item has been successfully updated.')) {
      return { success: true, message: div.innerText.trim() };
    }
  }
  return { success: false };
}
```

## Important Constraints

1. **NEVER load the /employees page content into context** - it contains a very large table
2. **Use JavaScript exclusively** for interacting with the /employees page
3. **Always verify** user identity before changing password
4. **Use `evaluate_script`** instead of `take_snapshot`/`click`/`wait_for` when on /employees page
5. After form submission, the page **will redirect** to /employees - wait 2 seconds before checking success

## HTML Table Structure Reference

The employees table has rows in this format:
```html
<tr class="second line_000">
  <td>user@email.com</td>
  <td>FirstName</td>
  <td>LastName</td>
  <td>role</td>
  <td>phone</td>
  <td>
    <a class="bttn edit" href="/employees/index/user-form/id/USER_ID/">edit</a>
    <a class="bttn delete" href="/employees/index/delete/id/USER_ID/">delete</a>
  </td>
  <!-- additional permission columns -->
</tr>
```

## Success Criteria

- User identity verified (name matches provided name)
- Password successfully changed
- Success message "Item has been successfully updated." found on the page

## Available Environments

The environments.yml file contains configurations for:

### Lower Environments
- BE QA
- VF PREPRO
- NA1 TEST
- NA2 TEST
- NA1 DEV
- NA1 PERF
- NA1 STAGING

### Production Environments
- BE PROD
- VF PROD
- NA1 PROD
- NA3 PROD
- AU1 PROD
- EU1 PROD
- UK1 PROD
- CA1 PROD
- JP1 PROD
- AE1 PROD
- JO1 PROD
- KR1 PROD
- ZA1 PROD
- FedRAMP Moderate
- AUSOV1 AU2
- EUSOV1 EU2
- UKSOV1 UK2
