#!/usr/bin/env node
const net = require('net');
const fs = require('fs');
const path = require('path');

const SOCKET_PATH = '/tmp/finance5_api.sock';

function callPerlAPI(action, params = {}) {
    return new Promise((resolve, reject) => {
        if (!fs.existsSync(SOCKET_PATH)) {
            reject(new Error(`Socket not found: ${SOCKET_PATH}`));
            return;
        }

        const client = net.createConnection(SOCKET_PATH, () => {
            const request = JSON.stringify({ action, ...params });
            client.write(request + '\n');
        });

        let data = '';
        client.on('data', (chunk) => {
            data += chunk.toString();
        });

        client.on('end', () => {
            try {
                const response = JSON.parse(data);
                resolve(response);
            } catch (e) {
                reject(new Error(`Invalid response: ${data}`));
            }
        });

        client.on('error', (err) => {
            reject(err);
        });
    });
}

async function main() {
    const command = process.argv[2];
    const args = process.argv.slice(3);

    try {
        switch (command) {
            case 'ping':
                console.log(await callPerlAPI('ping'));
                break;

            case 'list':
                console.log(JSON.stringify(await callPerlAPI('list_customers', { limit: parseInt(args[0]) || 10 }), null, 2));
                break;

            case 'search':
                console.log(JSON.stringify(await callPerlAPI('search_customers', { query: args[0], limit: parseInt(args[1]) || 20 }), null, 2));
                break;

            case 'get':
                // Bevorzuge Geschäftsnummer (customernumber) statt ID
                console.log(JSON.stringify(await callPerlAPI('get_customer', { 
                    customernumber: args[0]
                }), null, 2));
                break;

            case 'count':
                console.log(await callPerlAPI('count'));
                break;

            case 'list_quotations':
                console.log(JSON.stringify(await callPerlAPI('list_quotations', { limit: parseInt(args[0]) || 10 }), null, 2));
                break;

            case 'list_quotations_customer':
                console.log(JSON.stringify(await callPerlAPI('list_quotations_customer', { 
                    customernumber: args[0], 
                    limit: parseInt(args[1]) || 10 
                }), null, 2));
                break;

            case 'get_quotation':
                console.log(JSON.stringify(await callPerlAPI('get_quotation', { 
                    quonumber: args[0]  // Geschäftsnummer statt ID
                }), null, 2));
                break;

            case 'get_quotation_pdf':
                const pdfResponse = await callPerlAPI('get_quotation_pdf', { 
                    quonumber: args[0],
                    template: args[1] || 'angebot'
                });
                
                if (pdfResponse.status === 'success' && pdfResponse.pdf?.base64) {
                    const filename = pdfResponse.pdf.filename || 'Angebot.pdf';
                    const pdfData = Buffer.from(pdfResponse.pdf.base64, 'base64');
                    fs.writeFileSync(filename, pdfData);
                    console.log(`PDF saved: ${filename} (${pdfResponse.pdf.size_bytes} bytes)`);
                } else {
                    console.log('PDF generation failed:', pdfResponse);
                }
                break;

            default:
                console.log(`Usage: node client.js <command> [args]
Commands:
  ping                          - Test connection
  list [limit]                  - List customers
  search <query> [limit]        - Search customers
  get <customernumber>          - Get customer by number
  count                         - Count customers
  list_quotations [limit]       - List quotations
  list_quotations_customer <customernumber> [limit]  - List quotations for customer
  get_quotation <quonumber>     - Get quotation by number
  get_quotation_pdf <quonumber> [template]  - Get quotation PDF
`);
        }
    } catch (err) {
        console.error('Error:', err.message);
        process.exit(1);
    }
}

main();
