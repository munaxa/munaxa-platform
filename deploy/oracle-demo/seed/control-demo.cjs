// The demo's Control setup, run inside the control-api image (compose job control-seed) through
// Control's own services, so every change is audited like a portal click. Re-runnable.
//
//   SEED_STEP=catalogue  One deployment per product (work-demo, school-demo, docs-demo), one
//                        published "Demo" plan per product with every feature and no limit, and a
//                        credential for each deployment that has none. The new credentials are
//                        written to stdout as KEY=token lines, for bin/first-setup.sh to put
//                        straight into the server's state file (never shown).
//   SEED_STEP=company    One customer, "Munaxa Demo", holding the tenant each product reported
//                        (as scripts/aws/testing/control-test-company.cjs does in Testing), each
//                        with an ACTIVE subscription on its product's Demo plan.
'use strict';
require('reflect-metadata');
const { NestFactory } = require('@nestjs/core');
const { AppModule } = require('/app/dist/app.module');
const { loadEnvironment } = require('/app/dist/config/environment');
const { PrismaService } = require('/app/dist/core/prisma.service');
const { CatalogueService } = require('/app/dist/catalogue/catalogue.service');
const { CustomersService } = require('/app/dist/customers/customers.service');
const { SubscriptionsService } = require('/app/dist/subscriptions/subscriptions.service');

const STEP = process.env.SEED_STEP;
const CUSTOMER = 'Munaxa Demo';
const DEPLOYMENTS = {
  work: process.env.WORK_DEPLOYMENT || 'work-demo',
  school: process.env.SCHOOL_DEPLOYMENT || 'school-demo',
  docs: process.env.DOCS_DEPLOYMENT || 'docs-demo',
};
const TOKEN_KEY = {
  work: 'WORK_CONTROL_TOKEN',
  school: 'SCHOOL_CONTROL_TOKEN',
  docs: 'DOCS_CONTROL_TOKEN',
};
const FEATURES = {
  docs: ['api.access', 'integration.webhooks', 'sso.federation', 'audit.stream', 'esignature'],
  work: [
    'payroll',
    'compensation',
    'recruitment',
    'performance',
    'learning',
    'career',
    'relations',
    'assets',
  ],
  school: [
    'api',
    'ai_assistant',
    'sso',
    'jofotara',
    'advanced_reports',
    'automation',
    'branding',
    'white_label',
    'custom_integrations',
    'dedicated_support',
    'enterprise_security',
    'enterprise_ai',
    'bus_tracking',
  ],
};
const LIMITS = {
  docs: { users: null, 'storage.bytes': null },
  work: { employees: null },
  school: { students: null, campuses: null, staff: null, storage_gb: null },
};
const who = { kind: 'OPERATOR', subject: 'demo-setup:control-demo', permissions: new Set() };
const say = (s) => process.stderr.write(`control-seed: ${s}\n`);

async function catalogue(app) {
  const db = app.get(PrismaService);
  const catalogue = app.get(CatalogueService);
  for (const [product, name] of Object.entries(DEPLOYMENTS)) {
    let deployment = await db.productDeployment.findFirst({ where: { product, name } });
    if (deployment === null) {
      deployment = await catalogue.createDeployment(who, { product, name });
      say(`${product}: deployment ${name} created`);
    }
    const live = await db.serviceCredential.findFirst({
      where: { deploymentId: deployment.id, revokedAt: null },
    });
    if (live === null || process.env.REISSUE === 'yes') {
      const issued = await catalogue.issueCredential(who, deployment.id, 'demo server');
      if (typeof issued.token !== 'string') throw new Error(`${product}: no token returned`);
      process.stdout.write(`${TOKEN_KEY[product]}=${issued.token}\n`);
      say(`${product}: credential issued`);
    } else {
      say(`${product}: credential exists (REISSUE=yes to issue a new one)`);
    }

    const code = `${product}-demo`;
    let plan = await db.plan.findFirst({ where: { product, code } });
    if (plan === null) {
      plan = await catalogue.createPlan(who, {
        product,
        code,
        name: 'Demo',
        description: 'Every feature, no limit (demo server)',
      });
      say(`${product}: plan Demo created`);
    }
    const published = await db.planVersion.findFirst({
      where: { planId: plan.id, state: 'PUBLISHED' },
    });
    if (published === null) {
      await catalogue.sell(who, plan.id, {
        features: FEATURES[product],
        limits: LIMITS[product],
        trialDays: 0,
        graceDays: 30,
      });
      say(`${product}: plan Demo on sale`);
    }
  }
}

async function company(app) {
  const db = app.get(PrismaService);
  const customers = app.get(CustomersService);
  const subscriptions = app.get(SubscriptionsService);
  let customer = await db.customer.findFirst({ where: { name: CUSTOMER, status: 'ACTIVE' } });
  if (customer === null) {
    customer = await customers.create(who, { name: CUSTOMER });
    say(`customer ${CUSTOMER} created`);
  }
  for (const [product, name] of Object.entries(DEPLOYMENTS)) {
    const deployment = await db.productDeployment.findFirst({ where: { product, name } });
    if (deployment === null) throw new Error(`${product}: run SEED_STEP=catalogue first`);
    let link = await db.tenantLink.findFirst({ where: { customerId: customer.id, product } });
    if (link === null) {
      const linked = await db.tenantLink.findMany({
        where: { product, deploymentId: deployment.id },
      });
      const sightings = (
        await db.tenantSighting.findMany({ where: { deploymentId: deployment.id } })
      ).filter((s) => !linked.some((l) => l.tenantRef === s.tenantRef));
      if (sightings.length !== 1) {
        say(
          `${product}: not linked yet: ${sightings.length} unlinked tenants reported (the product must call Control first)`,
        );
        continue;
      }
      await customers.linkSightedTenant(
        who,
        customer.id,
        sightings[0].id,
        `${CUSTOMER} ${product}`,
      );
      link = await db.tenantLink.findFirst({ where: { customerId: customer.id, product } });
      say(`${product}: tenant linked`);
    }
    const live = await db.subscription.findFirst({
      where: { tenantLinkId: link.id, status: { notIn: ['EXPIRED', 'CANCELLED'] } },
    });
    if (live !== null) continue;
    const version = await db.planVersion.findFirst({
      where: { state: 'PUBLISHED', plan: { product, code: `${product}-demo` } },
    });
    await subscriptions.create(who, {
      tenantLinkId: link.id,
      planVersionId: version.id,
      start: 'ACTIVE',
      reason: 'Demo server',
    });
    say(`${product}: ACTIVE subscription on Demo`);
  }
}

async function main() {
  if (STEP !== 'catalogue' && STEP !== 'company')
    throw new Error('SEED_STEP must be catalogue or company');
  const app = await NestFactory.createApplicationContext(
    AppModule.with(loadEnvironment(process.env)),
    {
      logger: ['error'],
    },
  );
  try {
    await (STEP === 'catalogue' ? catalogue(app) : company(app));
  } finally {
    await app.close();
  }
}

main().then(
  () => process.exit(0), // the application context leaves timers running
  (e) => {
    say(`ERR ${e instanceof Error ? e.message : String(e)}`);
    process.exit(1);
  },
);
