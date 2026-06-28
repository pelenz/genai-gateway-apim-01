metadata description = 'Creates an Azure Cognitive Services instance.'
param name string
param location string = resourceGroup().location
param tags object = {}
@description('The custom subdomain name used to access the API. Defaults to the value of the name parameter.')
param customSubDomainName string = name
param deployments array = []
@description('Custom Responsible AI policies to create on the account. Each item: { name: string, properties: object } per Microsoft.CognitiveServices/accounts/raiPolicies. A deployment referencing one of these by raiPolicyName makes the account detectably pattern (a) — Microsoft.Default alone is not.')
param raiPolicies array = []
param kind string = 'OpenAI'

@allowed([ 'Enabled', 'Disabled' ])
param publicNetworkAccess string = 'Enabled'
param sku object = {
  name: 'S0'
}

param allowedIpRules array = []
param networkAcls object = empty(allowedIpRules) ? {
  defaultAction: 'Allow'
} : {
  ipRules: allowedIpRules
  defaultAction: 'Deny'
}
param disableLocalAuth bool = false

resource account 'Microsoft.CognitiveServices/accounts@2023-05-01' = {
  name: name
  location: location
  tags: tags
  kind: kind
  properties: {
    customSubDomainName: customSubDomainName
    publicNetworkAccess: publicNetworkAccess
    networkAcls: networkAcls
    disableLocalAuth: disableLocalAuth
  }
  sku: sku
}

// Custom RAI (Responsible AI) policies. A deployment that sets raiPolicyName to
// one of these is detectably pattern (a); Microsoft.Default cannot be — see the
// recon DiscoveryProbe audit-rigor rule.
resource raiPolicy 'Microsoft.CognitiveServices/accounts/raiPolicies@2024-10-01' = [for p in raiPolicies: {
  parent: account
  name: p.name
  properties: p.properties
}]

@batchSize(1)
resource deployment 'Microsoft.CognitiveServices/accounts/deployments@2023-05-01' = [for deployment in deployments: {
  parent: account
  name: deployment.name
  properties: {
    model: deployment.model
    raiPolicyName: contains(deployment, 'raiPolicyName') ? deployment.raiPolicyName : null
  }
  sku: contains(deployment, 'sku') ? deployment.sku : {
    name: 'Standard'
    capacity: 20
  }
  // The deployment references the RAI policy by string name, so Bicep can't infer
  // the dependency — make it explicit so the policy exists first.
  dependsOn: [raiPolicy]
}]

output endpoint string = account.properties.endpoint
output id string = account.id
output name string = account.name
