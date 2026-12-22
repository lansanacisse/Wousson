import type { Metadata } from 'next';

import {
  FeatureDetailPage,
  featurePageMetadata,
  featurePageParams,
} from '@/views/feature-page';

type PageProps = { params: Promise<{ page: string }> };

export function generateStaticParams() {
  return featurePageParams('en');
}

export async function generateMetadata({
  params,
}: PageProps): Promise<Metadata> {
  return featurePageMetadata('en', (await params).page);
}

export default async function Page({ params }: PageProps) {
  return <FeatureDetailPage locale="en" slug={(await params).page} />;
}
