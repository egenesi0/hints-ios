export class HttpError extends Error {
  status: number;
  constructor(status: number, message: string) {
    super(message);
    this.status = status;
  }
}

export async function getJSON(url: URL): Promise<any> {
  const response = await fetch(url, { signal: AbortSignal.timeout(10_000) });
  if (response.status === 404) throw new HttpError(404, "not found");
  if (!response.ok) throw new HttpError(502, `${url.hostname} answered ${response.status}`);
  return response.json();
}
