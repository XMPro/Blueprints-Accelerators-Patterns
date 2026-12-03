# XMPro Deployment Manager: Complete Implementation Guide

## Table of Contents

- [System Overview](#system-overview)
- [XMPro Category System](#xmpro-category-system)
  - [Understanding XMPro Categories](#understanding-xmpro-categories)
  - [XMPro Export Grouping Rules](#xmpro-export-grouping-rules)
  - [Why Category-Based Packaging Matters](#why-category-based-packaging-matters)
- [Package Structure Examples](#package-structure-examples)
- [Azure DevOps Integration](#azure-devops-integration)
  - [Git Repository Integration](#git-repository-integration)
  - [Package Deployment Workflow](#package-deployment-workflow)
- [Implementation Validation](#implementation-validation)
- [Azure DevOps Deployment Troubleshooting](#azure-devops-deployment-troubleshooting)
- [Proxy Requests & Authentication](#proxy-requests--authentication)
- [Browser Console Logging](#browser-console-logging)
- [Quick Reference](#quick-reference)
- [Conclusion](#conclusion)

---

## System Overview

The XMPro Deployment Manager uses a sophisticated algorithm to minimize the total number of deployment packages within a solution by intelligently grouping components based on their `categoryId`. This optimization reduces API calls, prevents category conflicts, and ensures efficient deployment to Git repositories.

## XMPro Category System

### Understanding XMPro Categories

In the XMPro platform, components are organized using a category-based system where each component type uses **distinct category namespaces**:

#### **Component Types & Category Namespaces:**
- **Applications & Data Streams**: Share the same category namespace (e.g., `ANALYTICS`, `SENSOR-DATA`, `REPORTING`)
- **Recommendations**: Use category IDs from the Recommendation category namespace
- **Recommendation Forms**: Use category IDs from the Recommendation Form category namespace

#### **Category ID Behavior:**
- **Applications & Data Streams**: Share the same category namespace, so they can have identical category IDs (e.g., both can use `ANALYTICS` category)
- **Recommendations**: Use separate category namespace from Apps/Data Streams
- **Recommendation Forms**: Use separate category namespace from other component types
- Components can only be mixed in packages if they belong to compatible grouping rules

### XMPro Export Grouping Rules

The XMPro Deployment Manager groups components by category ID to create optimized packages:

- **Applications + Data Streams**: Must share the same category ID to be grouped (shared namespace)
- **Recommendations**: Must share the same category ID to be grouped (separate namespace)
- **Recommendation Forms**: Must share the same category ID to be grouped (separate namespace)
- **Cross-Type Mixing**: Apps/DS can coexist with Recommendations and Forms in the same package
- Once components are assigned to a package, they are removed from consideration for subsequent packages

### Why Category-Based Packaging Matters

#### **Cross-Environment Category Consistency**
The category-based packaging strategy is **critical for XMPro deployment consistency** across environments:

**Business Requirement:**
When a solution is exported from one environment (e.g., Non-Production) and imported into another environment (e.g., Production), the **category mappings must remain consistent**.

**Example Scenario:**
- **Environment 1 (Non-Prod)**: 
  - App1 has category `ANALYTICS` 
  - DS1 has category `SENSOR-DATA`
- **Environment 2 (Production)**:
  - App1 must map to category `ANALYTICS`
  - DS1 must map to category `SENSOR-DATA`

**Why This Matters:**

- **Configuration Consistency**: Environment-specific configurations rely on predictable category structures

#### **Package Integrity Benefits**

By grouping components with identical categories in the same package:

1. **Atomic Deployment**: Related components deploy together, reducing partial deployment risks
2. **Category Validation**: Import process can validate category consistency before deployment
3. **Environment Mapping**: Target environment can map entire packages to appropriate category structures

#### **Cross-Environment Deployment Flow**

```
Non-Prod Environment                    Production Environment
┌─────────────────────┐                ┌─────────────────────┐
│ App1: ANALYTICS     │                │ App1: ANALYTICS     │
│ DS1:  SENSOR        │ ──Package 1──▶ │ DS1:  SENSOR        │
│ Rec1: MAINT         │                │ Rec1: MAINT         │
└─────────────────────┘                └─────────────────────┘
```

**Result**: Categories maintain their relationships and dependencies across environments, ensuring solution behavior consistency.

## Package Structure Examples

### Example 1: Perfect Category Alignment

**Input Components (XMPro Category IDs):**
- App1 (category: `ANALYTICS`)
- App2 (category: `ANALYTICS`)
- DS1 (category: `ANALYTICS`)
- DS2 (category: `ANALYTICS`)
- Rec1 (Rec category: `MAINTENANCE`)
- Rec2 (Rec category: `MAINTENANCE`)

**XMPro Processing:**
- Apps and Data Streams all share the same category (`ANALYTICS`) → can be grouped together
- Recommendations share the same category (`MAINTENANCE`) → can be grouped together
- All component types have internal consistency → optimal single package

**Output:**
- **Package 1** (`v1.0.0-1`): App1, App2, DS1, DS2, Rec1, Rec2
- **Total Packages:** 1 (Optimal - all Apps/DS share category, all Recommendations share category)

### Example 2: Category Conflicts Requiring Separation
**Input Components (XMPro Category IDs):**
- App1 (category: `ANALYTICS`)
- App2 (category: `REPORTING`)
- DS1 (category: `SENSOR-DATA`)
- DS2 (category: `WEATHER-API`)
- Rec1 (Rec category: `MAINTENANCE`)
- Rec2 (Rec category: `SAFETY`)

**XMPro Processing:**
- Apps/DS have different categories (`ANALYTICS`, `REPORTING`, `SENSOR-DATA`, `WEATHER-API`) → must be separated by category
- Recommendations have different categories (`MAINTENANCE` vs `SAFETY`) → must be separated
- Algorithm creates separate packages for each unique category combination

**Output:**
- **Package 1** (`v1.0.0-1`): App1, Rec1 (ANALYTICS + MAINTENANCE)
- **Package 2** (`v1.0.0-2`): App2, Rec2 (REPORTING + SAFETY)
- **Package 3** (`v1.0.0-3`): DS1 (SENSOR-DATA)
- **Package 4** (`v1.0.0-4`): DS2 (WEATHER-API)
- **Total Packages:** 4 (Each component has unique category requiring separation)

### Example 3: Optimal Mixed Category Grouping
**Input Components (XMPro Category IDs):**
- App1 (category: `ANALYTICS`)
- App2 (category: `REPORTING`)
- DS1 (category: `SENSOR-DATA`)
- DS2 (category: `SENSOR-DATA`)
- Rec1 (Rec category: `MAINTENANCE`)
- Rec2 (Rec category: `SAFETY`)

**XMPro Processing:**
- DS1 & DS2 can be grouped (same category: `SENSOR-DATA`)
- App1 & App2 must be separated (different categories: `ANALYTICS` vs `REPORTING`)
- Rec1 & Rec2 must be separated (different categories: `MAINTENANCE` vs `SAFETY`)
- Algorithm optimizes by pairing isolated components with grouped ones

**Output:**

- **Package 1** (`v1.0.0-1`): App1, DS1, DS2, Rec1 (ANALYTICS/SENSOR-DATA + MAINTENANCE)
- **Package 2** (`v1.0.0-2`): App2, Rec2 (REPORTING + SAFETY)
- **Total Packages:** 2 (Optimal - maximizes components per package while respecting constraints)

**Rationale:**

- Package 1: App1 seeds the package, DS1 & DS2 added together (same category), Rec1 added independently
- Package 2: App2 must be separate (different category), Rec2 must be separate (different category)

## Azure DevOps Integration

### Git Repository Integration

The XMPro Deployment Manager integrates with **Azure DevOps repositories** within your client project to store and version packaged solutions.

### Package Deployment Workflow

#### **Repository Organization Benefits**

- **Branch-based Environments**: Different branches can represent different target environments
- **Solution Isolation**: Each solution maintains its own directory structure
- **Version History**: Complete audit trail of all deployments and changes

## Implementation Validation

### Package Validation Process

The validation process checks package contents for integrity:

1. **Duplicate Detection**: Verify no duplicate application, data stream, or recommendation IDs exist within a package
2. **Category Consistency**: Ensure all components respect the category grouping rules
3. **Completeness Check**: Confirm all selected components are assigned to a package
4. **Issue Tracking**: Collect and report any validation issues before deployment

## Azure DevOps Deployment Troubleshooting

### Common Authentication Issues

#### **PAT Token Expired**

**Symptoms:**

- Previously working deployments suddenly fail with 401 Unauthorized
- Package export process stops during Git authentication step

**Resolution:**

1. Navigate to Personal Access Tokens in Azure settings
2. Check expiration date of existing tokens
3. Create new token with same scopes (Code (Read & Write))
4. Update XMPro Deployment Manager configuration with new token
5. Test deployment to verify resolution

#### **Insufficient Repository Permissions**
**Symptoms:**
- Authentication succeeds but package deployment fails with 403 Forbidden
- Some repository operations work, others are blocked

**Resolution:**
1. Verify PAT token includes **Code (Read & Write)** scope
2. Confirm user has **Contributor** or **Build Administrator** permissions in your Azure DevOps project
3. Check that target repository exists and is accessible
4. Contact your project administrator if permissions issues persist

#### **Repository Not Found**
**Symptoms:**
- Deployment fails during repository validation step
- Error message indicates repository path cannot be found

**Resolution:**
1. Verify repository URL format: `https://{your-organization}.visualstudio.com/{your-project}/_git/{repository-name}`
2. Confirm repository exists in your Azure DevOps project
3. Check branch name configuration (case-sensitive)
4. Ensure solution name doesn't contain invalid path characters

### Package Deployment Issues

#### **Tag Conflicts**
**Symptoms:**
- Package deployment fails with "tag already exists" error
- Version tag generation encounters duplicates

**Resolution:**
1. Check existing tags in target repository branch/solution path
2. Increment base version tag to avoid conflicts
3. Consider using timestamp-based versioning for development environments
4. Clean up obsolete tags if repository maintenance allows

#### **Partial Package Deployment**
**Symptoms:**
- Some packages in sequence deploy successfully, others fail
- Category-based grouping appears inconsistent

**Resolution:**
1. Review console output for specific package failure details
2. Verify all components have valid category IDs
3. Check for component dependency issues within packages
4. Re-deploy failed packages after resolving the underlying issues

### Security Best Practices

#### **PAT Token Management**
- **Rotation Schedule**: Update PAT tokens every 90 days
- **Scope Minimization**: Use only required permissions (Code (Read & Write))
- **Secure Storage**: Store tokens in XMPro variables, never in repository files
- **Encrypted Mapping**: Map `GitPassword` to an **Encrypted** server variable (e.g. `DM Git Password`) in the metablock's Value Mapping panel, never as a plain value
- **Check Before Sharing an Export**: The application package carries each metablock's Value Mapping. Before sharing an exported `.xapp`, confirm the Git mapping holds server variable references only. A value once typed into a mapping field stays in the page after the field is switched to a server variable, and exports carry it. To remove it, delete the mapping key and add it again, mapped straight to the server variable (a static field cannot be saved empty)
- **Rotate After Exposure**: If a PAT was ever mapped as a plain value, or sat in an application export that left your environment, revoke it in Azure DevOps and issue a new one
- **Immediate Revocation**: Revoke compromised tokens immediately via Azure DevOps

#### **Repository Access Control**
- **Branch Protection**: Configure branch policies for main/production branches
- **Access Reviews**: Regularly review repository permissions and PAT token usage
- **Audit Trails**: Monitor deployment activities through Git history and Azure DevOps logs

## Proxy Requests & Authentication

The metablock authenticates with XMPro APIs using a Bearer token obtained automatically from the active XMPro session. This is controlled by the **Proxy Requests** toggle in each metablock's Value Mapping panel.

### How it works

- When an **Encrypted** server variable is mapped and Proxy Requests is ON, XMPro installs an interceptor that injects a fresh Bearer token into the metablock on each load
- The metablock scrapes this token automatically — no explicit token value mapping is required
- Without Proxy Requests enabled, all API calls will return 401 Unauthorized

### ZIP imports

File uploads bypass the proxy and are sent directly using the token injected by the interceptor. This is by design and requires no additional configuration — enabling Proxy Requests is sufficient.

### If you see 401 errors

1. Open the **Value Mapping** panel on the affected metablock in Application Designer
2. Confirm **Proxy Requests** is enabled
3. Confirm at least one **Encrypted** server variable (e.g. `DM Git Password`) is mapped — this is required to activate the toggle

> **Note**: Proxy Requests is pre-configured in the application package. It should only need attention if the metablock was reconfigured or the Value Mapping was reset after import.

## Browser Console Logging

From this release the Export and Import metablocks keep the browser console quiet by default.

- **Debug output is off by default.** Only warnings and errors are written to the console.
- **All output is redacted.** Passwords, PATs, tokens, `credentials` objects, URL user info and Bearer tokens are masked before anything is logged or shown on screen, including server error messages that echo a credential.
- **Turn debug output on** for the current browser only, from the developer tools console on the application page, then reload the page:

  ```javascript
  localStorage['xmpro.deploymentManager.debug'] = '1'
  ```

- **Turn it off again** with `localStorage.removeItem('xmpro.deploymentManager.debug')` and reload.

Debug output is redacted too, so it is safe to share in a support request. Unresolved `{{server variable}}` references are reported by name only.

> **Upgrading from an earlier package**: earlier Export metablocks logged the full Value Mapping and every Git request body to the console, so a mapped PAT was readable by anyone with developer tools open on the export page. Import this package, then rotate any PAT that was used with an earlier version.

## Quick Reference

### Repository URL Format

```
https://company.visualstudio.com/project_name/_git/repository-name
```

### Deployment Command Structure

```
Branch: {environment-branch}
Solution: {solution-name}
Tags: {base-version}-1, {base-version}-2, {base-version}-N
```

## Conclusion

The XMPro Deployment Manager's package optimization algorithm successfully balances **deployment efficiency** with **platform constraints**. By intelligently grouping components based on category IDs while maintaining sequential version tagging, it ensures minimal package count without compromising deployment integrity.

The algorithm's greedy approach with optimization passes provides near-optimal results for most real-world component distributions, significantly reducing deployment time and complexity for XMPro solutions.