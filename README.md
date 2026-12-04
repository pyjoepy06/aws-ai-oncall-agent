# AWS Intelligent On-Call Agent

Twilio Voice + API Gateway + Python Lambda. Development prototype only. Do not register with a production on-call system until automated call acceptance is authorized and escalation behavior is verified.

## Deploy
1. Install Terraform, AWS CLI and Python 3.12.
2. Authenticate to a development AWS account.
3. From the repository root run `python3 -m pip install -r src/requirements.txt -t build` and `cp src/handler.py build/`.
4. Run `cd terraform && terraform init && terraform apply`. Supply a confirmed SNS email address when prompted.
5. Store the Twilio Auth Token as the plaintext secret value using the AWS Secrets Manager console (never commit it or put it in Terraform state).
6. Confirm the SNS email subscription.
7. Set the Twilio number's incoming voice webhook to the voice_url output, HTTP POST.
8. Test with your own phone, simulating the automated prompt and representative.

The prototype notifies via email (mobile email app), waits five seconds, sends digit 1, waits ten seconds, then identifies itself as an automated assistant. Timings are assumptions. It does not claim human acknowledgment. No recordings or transcription. Production requires caller filtering, delivery confirmation, deduplication, failure escalation and employer approval. A successful SNS publish does not prove delivery.

## Cleanup
Run terraform destroy. Release the Twilio number separately if no longer needed.
