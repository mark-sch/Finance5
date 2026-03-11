#!/usr/bin/env node

const net = require('net');
const fs = require('fs');
const path = require('path');

const SOCKET_PATH = '/tmp/finance5_api.sock';

// Hilfsfunktion: JSON-RPC über Unix Socket
function callPerlAPI(action, params = {}) {
    return new Promise((resolve, reject) => {
        const client = net.createConnection(SOCKET_PATH);
        let responseData = '';
        let resolved = false;
        let dataTimeout = null;
        let fallbackTimeout = null;

        const request = JSON.stringify({
            action: action,
            ...params
        });

        // Cleanup-Funktion: alle Ressourcen freigeben
        const cleanup = () => {
            clearTimeout(dataTimeout);
            clearTimeout(fallbackTimeout);
            client.removeAllListeners();
            client.destroy();
        };

        client.on('connect', () => {
            console.log(`\n📤 Sending: ${action}`);
            client.write(request + '\n');
            client.end();  // FIN senden
        });

        client.on('data', (data) => {
            responseData += data.toString();
            
            // Nach Empfang kurz warten, dann auflösen
            clearTimeout(dataTimeout);
            dataTimeout = setTimeout(() => {
                if (!resolved) {
                    resolved = true;
                    cleanup();
                    
                    try {
                        responseData = responseData.trim();
                        if (!responseData) {
                            reject(new Error('Empty response'));
                            return;
                        }
                        const response = JSON.parse(responseData);
                        resolve(response);
                    } catch (e) {
                        reject(new Error(`Invalid JSON: ${e.message}`));
                    }
                }
            }, 50);
        });

        client.on('error', (err) => {
            if (resolved) return;
            resolved = true;
            cleanup();
            reject(new Error(`Socket error: ${err.message}`));
        });

        // Fallback Timeout
        fallbackTimeout = setTimeout(() => {
            if (!resolved) {
                resolved = true;
                cleanup();
                reject(new Error('Timeout'));
            }
        }, 5000);
    });
}

// CLI Menü
async function main() {
    console.log('╔════════════════════════════════════════╗');
    console.log('║   Finance5 API Client (Node.js)        ║');
    console.log('║   Connecting via Unix Domain Socket    ║');
    console.log('╚════════════════════════════════════════╝');

    // Test: Ping
    try {
        const ping = await callPerlAPI('ping');
        console.log('✅ Server reachable:', ping.message);
    } catch (err) {
        console.error('❌ Cannot connect:', err.message);
        process.exit(1);
    }

    const args = process.argv.slice(2);
    const command = args[0];
    let exitCode = 0;

    try {
        switch (command) {
            case 'list':
                console.log('\n📋 Listing customers...');
                const list = await callPerlAPI('list_customers', { 
                    limit: parseInt(args[1]) || 10 
                });
                
                if (list.status === 'success') {
                    console.log(`\nFound ${list.count} customers:\n`);
                    console.table(list.customers);
                } else {
                    console.error('Error:', list.message);
                }
                break;

            case 'search':
                const query = args[1] || '';
                console.log(`\n🔍 Searching for "${query}"...`);
                const search = await callPerlAPI('search_customers', { 
                    query: query,
                    limit: parseInt(args[2]) || 10
                });
                
                if (search.status === 'success') {
                    console.log(`\nFound ${search.count} matches:`);
                    if (search.count > 0) {
                        search.customers.forEach(c => {
                            console.log(`\n  ID: ${c.id} | ${c.name}`);
                            console.log(`  City: ${c.city}`);
                        });
                    }
                }
                break;

            case 'get':
                const id = args[1];
                if (!id) {
                    console.error('Usage: node client.js get <id>');
                    process.exit(1);
                }
                console.log(`\n📄 Fetching customer ${id}...`);
                const customer = await callPerlAPI('get_customer', { id: parseInt(id) });
                
                if (customer.status === 'success') {
                    const c = customer.customer;
                    console.log('\n┌─────────────────────────────────────────┐');
                    console.log('│  CUSTOMER DETAILS                       │');
                    console.log('├─────────────────────────────────────────┤');
                    console.log(`│  ID:              ${String(c.id).padEnd(27)}│`);
                    console.log(`│  Customer No.:    ${String(c.customernumber || '-').padEnd(27)}│`);
                    console.log(`│  Name:            ${String(c.name).padEnd(27)}│`);
                    console.log(`│  Street:          ${String(c.street || '-').padEnd(27)}│`);
                    console.log(`│  ZIP/City:        ${String((c.zipcode || '') + ' ' + (c.city || '')).padEnd(27)}│`);
                    console.log(`│  Country:         ${String(c.country || '-').padEnd(27)}│`);
                    console.log(`│  Email:           ${String(c.email || '-').padEnd(27)}│`);
                    console.log(`│  Phone:           ${String(c.phone || '-').padEnd(27)}│`);
                    console.log(`│  Tax ID:          ${String(c.taxnumber || '-').padEnd(27)}│`);
                    console.log('└─────────────────────────────────────────┘');
                } else {
                    console.error('❌ Error:', customer.message);
                }
                break;

            case 'count':
                console.log('\n📊 Counting customers...');
                const count = await callPerlAPI('get_customer_count');
                if (count.status === 'success') {
                    console.log(`\n✅ Total active customers: ${count.count}`);
                } else {
                    console.error('❌ Error:', count.message);
                }
                break;

            // Angebots-Funktionen (Quotations)
            case 'list_quotations':
                console.log('\n📋 Listing quotations...');
                const quotes = await callPerlAPI('list_quotations', { 
                    limit: parseInt(args[1]) || 10 
                });
                
                if (quotes.status === 'success') {
                    console.log(`\nFound ${quotes.count} quotations:\n`);
                    if (quotes.count > 0) {
                        quotes.quotations.forEach(q => {
                            console.log(`\n  Angebot: ${q.quonumber || 'N/A'}`);
                            console.log(`  ID: ${q.id} | Datum: ${q.transdate || 'N/A'}`);
                            console.log(`  Kunde: ${q.customer?.name || 'N/A'} (${q.customer?.customernumber || 'N/A'})`);
                            console.log(`  Betrag: ${q.amount || 0} | Status: ${q.closed ? 'Geschlossen' : 'Offen'}`);
                            console.log(`  ---`);
                        });
                    }
                } else {
                    console.error('❌ Error:', quotes.message);
                }
                break;

            case 'list_quotations_customer':
                const custNum = args[1];
                if (!custNum) {
                    console.error('Usage: node client.js list_quotations_customer <customer_number> [limit]');
                    process.exit(1);
                }
                console.log(`\n📋 Listing quotations for customer ${custNum}...`);
                const quotesCust = await callPerlAPI('list_quotations_customer', { 
                    customernumber: custNum,
                    limit: parseInt(args[2]) || 10 
                });
                
                if (quotesCust.status === 'success') {
                    console.log(`\nFound ${quotesCust.count} quotations:\n`);
                    if (quotesCust.count > 0) {
                        quotesCust.quotations.forEach(q => {
                            console.log(`  ${q.quonumber} | ${q.transdate} | ${q.amount} | ${q.closed ? 'Geschl.' : 'Offen'}`);
                        });
                    }
                } else {
                    console.error('❌ Error:', quotesCust.message);
                }
                break;

            case 'get_quotation':
                const quoteNum = args[1];
                if (!quoteNum) {
                    console.error('Usage: node client.js get_quotation <quonumber>');
                    process.exit(1);
                }
                console.log(`\n📄 Fetching quotation ${quoteNum}...`);
                const quote = await callPerlAPI('get_quotation', { quonumber: quoteNum });
                
                if (quote.status === 'success') {
                    const q = quote.quotation;
                    console.log('\n┌─────────────────────────────────────────┐');
                    console.log('│  QUOTATION DETAILS                      │');
                    console.log('├─────────────────────────────────────────┤');
                    console.log(`│  ID:              ${String(q.id).padEnd(27)}│`);
                    console.log(`│  Angebots-Nr.:    ${String(q.quonumber || '-').padEnd(27)}│`);
                    console.log(`│  Auftrags-Nr.:    ${String(q.ordnumber || '-').padEnd(27)}│`);
                    console.log(`│  Datum:           ${String(q.transdate || '-').padEnd(27)}│`);
                    console.log(`│  Gültig bis:      ${String(q.reqdate || '-').padEnd(27)}│`);
                    console.log(`│  Status:          ${String(q.closed ? 'Geschlossen' : 'Offen').padEnd(27)}│`);
                    console.log(`│  Typ:             ${String(q.type || '-').padEnd(27)}│`);
                    console.log(`│  Netto:           ${String(q.netamount || 0).padEnd(27)}│`);
                    console.log(`│  Brutto:          ${String(q.amount || 0).padEnd(27)}│`);
                    console.log('├─────────────────────────────────────────┤');
                    if (q.customer) {
                        console.log('│  CUSTOMER                               │');
                        console.log(`│  Name:            ${String(q.customer.name || '-').padEnd(27)}│`);
                        console.log(`│  Kunden-Nr.:      ${String(q.customer.customernumber || '-').padEnd(27)}│`);
                        console.log(`│  Stadt:          ${String(q.customer.city || '-').padEnd(27)}│`);
                    }
                    console.log('├─────────────────────────────────────────┤');
                    if (q.items && q.items.length > 0) {
                        console.log('│  ITEMS                                  │');
                        q.items.forEach((item, idx) => {
                            console.log(`│  ${String(idx + 1).padStart(2)}. ${String(item.description || 'Artikel').substring(0, 20).padEnd(23)}│`);
                            console.log(`│      Menge: ${String(item.qty).padEnd(5)} Preis: ${String(item.sellprice).padEnd(13)}│`);
                        });
                    }
                    console.log('└─────────────────────────────────────────┘');
                } else {
                    console.error('❌ Error:', quote.message);
                }
                break;

            case 'get_quotation_pdf':
                const pdfNum = args[1];
                const outputDir = args[2] || '.';  // Ausgabeverzeichnis (optional)
                if (!pdfNum) {
                    console.error('Usage: node client.js get_quotation_pdf <quonumber> [output_dir] [template]');
                    process.exit(1);
                }
                console.log(`\n📄 Generating PDF for quotation ${pdfNum}...`);
                const pdfResult = await callPerlAPI('get_quotation_pdf', { 
                    quonumber: pdfNum,
                    template: args[3] || 'angebot'
                });
                
                if (pdfResult.status === 'success') {
                    const filename = pdfResult.pdf?.filename || `Angebot_${pdfId}.pdf`;
                    const outputPath = path.join(outputDir, filename);
                    
                    if (pdfResult.pdf?.base64) {
                        // PDF speichern
                        try {
                            const pdfBuffer = Buffer.from(pdfResult.pdf.base64, 'base64');
                            fs.writeFileSync(outputPath, pdfBuffer);
                            console.log('\n✅ PDF saved successfully!');
                            console.log(`  File: ${outputPath}`);
                            console.log(`  Size: ${pdfResult.pdf.size_bytes} bytes`);
                        } catch (err) {
                            console.error('❌ Error saving PDF:', err.message);
                            process.exit(1);
                        }
                    } else {
                        console.log('\n⚠️  PDF data not available (prototype mode)');
                    }
                    
                    console.log(`\n  Quotation: ${pdfResult.quotation?.quonumber || 'N/A'}`);
                    console.log(`  Customer:  ${pdfResult.quotation?.customer || 'N/A'}`);
                    console.log(`  Generated: ${pdfResult.pdf?.generated_at || 'N/A'}`);
                } else {
                    console.error('❌ Error:', pdfResult.message);
                }
                break;

            default:
                console.log('\nUsage:');
                console.log('  node client.js ping                          Test connection');
                console.log('  node client.js list [limit]                  List customers');
                console.log('  node client.js search <query>                Search customers');
                console.log('  node client.js get <id>                      Get customer details');
                console.log('  node client.js count                         Count all customers');
                console.log('');
                console.log('  Quotations:');
                console.log('  node client.js list_quotations [limit]                     List quotations');
                console.log('  node client.js list_quotations_customer <customernumber>   List by customer number');
                console.log('  node client.js get_quotation <quonumber>                   Get quotation by number');
                console.log('  node client.js get_quotation_pdf <quonumber> [dir] [tpl]   Generate & save PDF');
        }
    } catch (err) {
        console.error('❌ Error:', err.message);
        exitCode = 1;
    }
    
    // Sofort beenden (verhindert, dass der Event Loop auf offene Handles wartet)
    process.exit(exitCode);
}

main();
