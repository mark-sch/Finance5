# Finance5 - Agent Documentation

## Project Overview

Finance5 is an open-source German ERP (Enterprise Resource Planning) software for accounting, invoicing, inventory management, and financial reporting. It is based on the SQL-Ledger and kivitendo projects.

**Version**: 2018.4.80  
**License**: GNU GPL v2  
**Primary Language**: German (code comments and documentation)  
**Supported Languages**: German (de), English (en)

### Core Features
- Customer and vendor management (Kunden-/Lieferantenverwaltung)
- Product/article management (Warenwirtschaft)
- Quotes and invoicing (Angebote und Rechnungen)
- General ledger accounting (Geschäftsvorgänge buchen)
- Financial reporting and DATEV export (Berichte, DATEV-Schnittstelle)
- Warehouse management (Lagerwirtschaft)
- SEPA bank transfers

---

## Technology Stack

### Backend
- **Language**: Perl 5.10.1 or newer (required)
- **Database**: PostgreSQL 8.4 or newer (required)
- **Web Server**: Apache with mod_cgi or mod_fcgid (FastCGI support)
- **ORM**: Rose::DB::Object (RDBO) for database abstraction
- **Templating**: Template Toolkit (TT2) for HTML generation

### Frontend
- **JavaScript**: jQuery, jQuery UI
- **CSS**: Custom stylesheets in `css/` directory
- **Templates**: HTML::Template-style templates in `templates/webpages/`

### Document Generation
- **PDF**: PDF::API2, LaTeX (pdflatex/xetex), OpenDocument
- **Print Templates**: LaTeX (.tex), OpenDocument (.odt), Excel (optional)

---

## Project Structure

### Entry Points
| File | Purpose |
|------|---------|
| `dispatcher.pl` | Main CGI/FastCGI dispatcher for all requests |
| `login.pl` | User login entry point |
| `admin.pl` | Administrative interface entry point |
| `controller.pl` | Modern controller-based request handler |

### Core Directories

```
SL/                      # Core business logic modules (~40k lines)
  Auth/                  # Authentication (DB, LDAP)
  BackgroundJob/         # Background job processing
  Controller/            # Modern MVC controllers (24 controllers)
  DB/                    # Rose::DB::Object models (84 models)
  DBUpgrade2/            # Database migration scripts
  Dispatcher/            # Request dispatching logic
  Helper/                # Utility helpers
  Layout/                # UI layout management
  Locale/                # Localization handling
  Mailer/                # Email functionality
  Presenter/             # Data presentation layer
  SessionFile/           # Session management
  System/                # System utilities
  Template/              # Template processing plugins

templates/
  webpages/              # HTML templates for UI
  print/                 # Print templates (LaTeX, ODT)
  mail/                  # Email templates

sql/
  Pg-upgrade2/           # Database upgrade scripts
  *.sql                  # Initial schema and chart of accounts

locale/
  de/                    # German translations
  en/                    # English translations

js/                      # JavaScript files (jQuery-based)
css/                     # Stylesheets
menus/                   # Menu configuration (INI files)
config/                  # Configuration files
scripts/                 # Utility scripts
t/                       # Test suite
users/                   # User data and uploads
```

### Legacy .pl Scripts (Business Modules)
These files in the root directory are legacy entry points that act as both controllers and business logic:
- `am.pl` - Administration (chart of accounts, taxes, units)
- `ar.pl` - Accounts Receivable (Debitoren)
- `ap.pl` - Accounts Payable (Kreditoren)
- `gl.pl` - General Ledger (Hauptbuch)
- `is.pl` - Sales Invoices (Ausgangsrechnungen)
- `ir.pl` - Purchase Invoices (Eingangsrechnungen)
- `ic.pl` - Inventory Control (Artikelstamm)
- `oe.pl` - Orders/Quotations (Aufträge/Angebote)
- `ct.pl` - Customers/Vendors (Kunden/Lieferanten)
- `wh.pl` - Warehouse management (Lager)
- And others...

---

## Architecture

### Request Flow
1. **Entry**: `dispatcher.pl` or `login.pl` receives HTTP request
2. **Authentication**: `SL::Auth` validates session via `SL::Dispatcher::AuthHandler`
3. **Dispatching**: `SL::Dispatcher` routes to appropriate handler:
   - Legacy: calls `.pl` scripts directly
   - Modern: routes to `SL::Controller::*` classes via `controller.pl`
4. **Business Logic**: Core modules in `SL/` handle data processing
5. **ORM**: `SL::DB::*` models use Rose::DB::Object for database access
6. **Rendering**: `SL::Template` or `SL::Presenter` renders output

### Database Architecture
- **Auth Database**: `kivitendo_auth` - User/group authentication
- **Client Databases**: One per company/mandant (configured in admin)
- **Connection**: Via `SL::DBConnect` and `SL::DB`
- **Migrations**: Managed in `sql/Pg-upgrade2/` with `.sql` and `.pl` scripts

### Key Global Variables
The codebase uses package globals (legacy pattern):
- `$::form` - Form data and utilities (SL::Form instance)
- `$::auth` - Authentication object (SL::Auth)
- `$::locale` - Localization object (SL::Locale)
- `$::lxdebug` - Debug logging (SL::LXDebug)
- `$::request` - Current request (SL::Request)
- `%::myconfig` - User configuration

---

## Configuration

### Main Configuration File
`config/kivitendo.conf` (copy from `config/kivitendo.conf.default`)

Key sections:
```ini
[authentication]
admin_password = admin123
module = DB
cookie_name = kivitendo_session_id
session_timeout = 480

[authentication/database]
host = localhost
port = 5432
db = kivitendo_auth
user = postgres
password =

[paths]
userspath = users
spool = spool
templates = templates

[print_templates]
latex = 1
opendocument = 1

[debug]
global_level = NONE
file_name = /tmp/kivitendo-debug.log
```

### Template Paths
Templates are resolved in this order:
1. `templates/webpages/` - Web UI templates
2. `templates/print/[TemplateSet]/` - Print templates per template set
3. User-defined template sets

---

## Development Guidelines

### Code Style
- Use `strict` and `utf8` in all modules
- Legacy code uses package globals with `$main::` prefix
- New code should use `SL::Controller::Base` and proper encapsulation
- Subroutine entry: `$main::lxdebug->enter_sub()`
- Subroutine exit: `$main::lxdebug->leave_sub()`

### Adding a New Module
```perl
package SL::MyModule;

use utf8;
use strict;

use SL::DBUtils;  # Common database utilities
use SL::Common;   # Common functions

sub my_function {
  $main::lxdebug->enter_sub();
  
  my ($self, %params) = @_;
  my $myconfig = \%main::myconfig;
  my $form     = $main::form;
  
  # Your code here
  
  $main::lxdebug->leave_sub();
  return $result;
}

1;
```

### Database Models (Rose::DB::Object)
Located in `SL/DB/`. Example model structure:
```perl
package SL::DB::MyTable;

use strict;

use Rose::DB::Object::Helpers qw(as_tree);

use base qw(SL::DB::Object);

__PACKAGE__->meta->table('my_table');
__PACKAGE__->meta->columns(
  id          => { type => 'serial', primary_key => 1 },
  name        => { type => 'text' },
  # ...
);

__PACKAGE__->meta->initialize;

1;
```

### Creating Controllers
New features should use the controller pattern:
```perl
package SL::Controller::MyFeature;

use strict;

use parent qw(SL::Controller::Base);

use SL::DB::MyModel;

sub action_list {
  my ($self) = @_;
  
  $self->{objects} = SL::DB::Manager::MyModel->get_all;
  
  $self->render('my_feature/list', { layout => 1 });
}

1;
```

---

## Testing

### Running Tests
```bash
# Run all tests
perl t/test.pl

# Run specific test
perl t/test.pl t/001compile.t

# Run with database setup (required for most tests)
perl t/test.pl t/000setup_database.t
```

### Test Structure
- `t/000setup_database.t` - Database setup for testing
- `t/001compile.t` - Syntax check all modules
- `t/002goodperl.t` - Perl best practices
- `t/003safesys.t` - Safe system calls
- `t/004template.t` - Template validation
- `t/005no_tabs.t` - No tabs policy
- `t/006spellcheck.t` - Spell checking
- `t/011pod.t` - POD documentation
- `t/*/` - Feature-specific test directories

### Writing Tests
```perl
use strict;
use Test::More tests => 5;

use SL::MyModule;

ok(my $obj = SL::MyModule->new, 'Object creation');
is($obj->method, 'expected', 'Method returns correct value');
# ...
```

---

## Database Migrations

Migration scripts are in `sql/Pg-upgrade2/`:
- `.sql` files for pure SQL migrations
- `.pl` files for complex migrations with Perl logic

Naming convention: `descriptive_name.sql` or `descriptive_name.pl`

Migration scripts are executed in alphabetical order during database upgrade.

---

## Localization

Translation files are in `locale/de/` and `locale/en/`.

To extract translatable strings:
```bash
perl scripts/locales.pl
```

In templates:
```html
[% 'Text to translate' | $T8 %]
```

In Perl code:
```perl
my $translated = $::locale->text('Text to translate');
```

---

## Utility Scripts

Located in `scripts/`:

| Script | Purpose |
|--------|---------|
| `installation_check.pl` | Verify Perl module dependencies |
| `locales.pl` | Extract and update translation strings |
| `task_server.pl` | Background job daemon |
| `dbupgrade2_tool.pl` | Database upgrade utility |
| `rose_auto_create_model.pl` | Auto-generate RDBO models from DB schema |
| `csv-import-from-shell.sh` | CSV data import |
| `spawn_oo.pl` | OpenOffice daemon for PDF conversion |

---

## Security Considerations

- All database access is parameterized (SQL injection protection via DBI)
- Authentication via sessions stored in PostgreSQL
- Optional LDAP authentication support
- Failed login penalty (`failed_login_penalty` config option)
- CSRF protection for forms
- File uploads restricted to specific directories

---

## Common Tasks

### Check Installation
```bash
perl scripts/installation_check.pl
```

### Reset Admin Password
Edit `config/kivitendo.conf`:
```ini
[authentication]
admin_password = newpassword
```

### Enable Debug Mode
```ini
[debug]
global_level = TRACE QUERY
file_name = /tmp/kivitendo-debug.log
```

### Add New Print Template
1. Create template in `templates/print/[TemplateSet]/`
2. Supported formats: `.tex` (LaTeX), `.odt` (OpenDocument), `.html`
3. Register in administration interface

---

## References

- **Documentation**: `doc/kivitendo-Dokumentation.pdf` (German)
- **Upgrade Notes**: `doc/UPGRADE` (German)
- **Changelog**: `doc/changelog`
- **Demo**: https://my.finance5.de
