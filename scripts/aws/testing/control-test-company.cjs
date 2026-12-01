// One Testing customer in Control that holds every app (owner, 1 Dec 2026: "make the test unified for
// all applications like company Munaxa Test"). Runs inside the control-api image (one ECS RunTask,
// command ["node", "-e", <this file>]), through Control's own services, so every change is audited
// like a portal click. Re-runnable: a second run changes nothing.
//
//   CUSTOMER_NAME  the customer's name (default "Munaxa Test")
//   APPLY=yes      write; anything else is a dry run that only prints the steps
//   CLOSE_EMPTY=yes  also close other active customers that hold no tenant and no onboarding
//
// Steps: find the customer by name, else the one holding the Docs Testing tenant (renamed); link the
// one unlinked Docs, Work and School tenant each deployment reported (refuses if there are several
// or the tenant belongs to another customer); give each linked tenant an ACTIVE subscription on the
// product's only published plan if it has no live one. Testing only: refuses unless NODE_ENV is set
// and OPERATOR_AUTH_ISSUER is the Testing Identity.
'use strict';
require('reflect-metadata');
const { NestFactory } = require('@nestjs/core');
const { AppModule } = require('/app/dist/app.module');
const { loadEnvironment } = require('/app/dist/config/environment');
const { PrismaService } = require('/app/dist/core/prisma.service');
const { CustomersService } = require('/app/dist/customers/customers.service');
const { SubscriptionsService } = require('/app/dist/subscriptions/subscriptions.service');

const NAME = (process.env.CUSTOMER_NAME || 'Munaxa Test').trim();
const APPLY = process.env.APPLY === 'yes';
const CLOSE_EMPTY = process.env.CLOSE_EMPTY === 'yes';
const PRODUCTS = ['docs', 'work', 'school'];
const LABEL = { docs: 'Docs', work: 'Work', school: 'School' };
const ENDED = ['EXPIRED', 'CANCELLED'];
const who = {
  kind: 'OPERATOR',
  subject: 'testing-setup:control-test-company',
  permissions: new Set(),
};
const log = (s) => process.stdout.write(`${APPLY ? '' : '[dry run] '}${s}\n`);

async function main() {
  if (process.env.OPERATOR_AUTH_ISSUER !== 'https://id.test.munaxa.com') {
    throw new Error('Testing only: OPERATOR_AUTH_ISSUER is not the Testing Identity');
  }
  const app = await NestFactory.createApplicationContext(
    AppModule.with(loadEnvironment(process.env)),
    { logger: ['error'] },
  );
  try {
    const db = app.get(PrismaService);
    const customers = app.get(CustomersService);
    const subscriptions = app.get(SubscriptionsService);
    const deployments = await db.productDeployment.findMany();
    const deploymentOf = (p) => {
      const d = deployments.filter((x) => x.product === p);
      if (d.length !== 1) throw new Error(`${p}: expected one deployment, found ${d.length}`);
      return d[0];
    };

    // 1. The customer.
    let customer = await db.customer.findFirst({ where: { name: NAME, status: 'ACTIVE' } });
    if (customer === null) {
      const docsLink = await db.tenantLink.findFirst({
        where: { product: 'docs', deploymentId: deploymentOf('docs').id },
        include: { customer: true },
      });
      if (docsLink !== null) {
        log(`rename customer "${docsLink.customer.name}" to "${NAME}" (it holds the Docs tenant)`);
        customer = APPLY
          ? await customers.update(who, docsLink.customerId, docsLink.customer.version, {
              name: NAME,
            })
          : docsLink.customer;
      } else {
        log(`create customer "${NAME}"`);
        customer = APPLY
          ? await customers.create(who, { name: NAME })
          : { id: '(new)', name: NAME };
      }
    } else {
      log(`customer "${NAME}" exists`);
    }

    // 2. One tenant per app.
    for (const product of PRODUCTS) {
      const deployment = deploymentOf(product);
      const mine = await db.tenantLink.findFirst({ where: { customerId: customer.id, product } });
      if (mine !== null) {
        log(`${LABEL[product]}: tenant ${mine.tenantRef} already linked`);
        continue;
      }
      const linked = await db.tenantLink.findMany({
        where: { product, deploymentId: deployment.id },
      });
      const sightings = (
        await db.tenantSighting.findMany({ where: { deploymentId: deployment.id } })
      ).filter((s) => !linked.some((l) => l.tenantRef === s.tenantRef));
      if (sightings.length !== 1) {
        log(
          `${LABEL[product]}: NOT linked: ${sightings.length} unlinked tenants reported by ${deployment.name}` +
            (linked.length > 0
              ? `, and ${linked.length} held by another customer (move it in the portal)`
              : ''),
        );
        continue;
      }
      log(
        `${LABEL[product]}: link tenant ${sightings[0].tenantRef} as "${NAME} ${LABEL[product]}"`,
      );
      if (APPLY)
        await customers.linkSightedTenant(
          who,
          customer.id,
          sightings[0].id,
          `${NAME} ${LABEL[product]}`,
        );
    }

    // 3. A live subscription on each.
    const links =
      customer.id === '(new)'
        ? []
        : await db.tenantLink.findMany({ where: { customerId: customer.id } });
    for (const link of links) {
      const live = await db.subscription.findFirst({
        where: { tenantLinkId: link.id, status: { notIn: ENDED } },
      });
      if (live !== null) {
        log(
          `${LABEL[link.product]}: subscription ${live.status} until ${live.expiresAt?.toISOString() ?? 'open'}`,
        );
        continue;
      }
      const versions = await db.planVersion.findMany({
        where: { state: 'PUBLISHED', plan: { product: link.product } },
        include: { plan: true },
      });
      if (versions.length !== 1) {
        log(
          `${LABEL[link.product]}: NO subscription added: ${versions.length} published plans, pick one in the portal`,
        );
        continue;
      }
      log(`${LABEL[link.product]}: add ACTIVE subscription on plan "${versions[0].plan.name}"`);
      if (APPLY)
        await subscriptions.create(who, {
          tenantLinkId: link.id,
          planVersionId: versions[0].id,
          start: 'ACTIVE',
          reason: 'One Testing company for all apps',
        });
    }

    // 4. Other empty customers.
    if (CLOSE_EMPTY) {
      const empty = await db.customer.findMany({
        where: {
          status: 'ACTIVE',
          id: { not: customer.id },
          tenants: { none: {} },
          onboardings: { none: {} },
        },
      });
      for (const c of empty) {
        log(`close empty customer "${c.name}" (reopen in the portal if needed)`);
        if (APPLY) await customers.update(who, c.id, c.version, { status: 'CLOSED' });
      }
    }
  } finally {
    await app.close();
  }
}

main().then(
  () => {
    log('done');
    process.exit(0); // the application context leaves timers running
  },
  (e) => {
    process.stderr.write(`ERR ${e instanceof Error ? e.message : String(e)}\n`);
    process.exit(1);
  },
);
