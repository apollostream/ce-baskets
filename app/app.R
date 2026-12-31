# Household comparison page. Runs on this computer only (127.0.0.1); see start.sh.
root <- normalizePath(Sys.getenv("CE_ROOT", "..")); assign("root", root, envir = globalenv())
suppressPackageStartupMessages({library(shiny); library(ggplot2)})
for (f in c("run_models", "model_joint", "compare", "answer", "wealth")) source(file.path(root, "R", paste0(f, ".R")))
MODEL <- readRDS(file.path(root, "data/derived/model.rds")); CPI <- load_cpi(file.path(root, "data/prices")); PHONE <- load_phone(file.path(root, "data/prices"))
WEALTH <- readRDS(file.path(root, "data/derived/wealth.rds")); OWN <- c(W_ASSETS, W_DEBTS)
ENTRY <- Sys.getenv("CE_ENTRY", file.path(root, "private", "entries.rds")) # CE_ENTRY: used by tests only
LAB <- c(food_home = "Groceries", food_away = "Dining out", housing = "Housing payment", utilities = "Utilities and phone", vehicles = "Vehicle purchases",
  transport_other = "Other transportation", health = "Healthcare", entertainment = "Entertainment", clothing_care = "Clothing and personal care",
  education_childcare = "Education and childcare", contributions = "Gifts and donations", other = "Everything else", total = "Total", total_ex_vehicles = "Total without vehicle purchases", income = "Income before taxes")
HELP <- c(food_home = "Supermarket bills, including household supplies.", food_away = "Restaurants, takeout, school meals, food on trips.",
  housing = "Rent; or mortgage interest, property tax, home insurance and repairs. Leave out mortgage principal.", utilities = "Electricity, gas, water, trash, phone. Internet goes in everything else.",
  vehicles = "Always for the whole 12 months: car, truck or motorcycle price less trade-in. Not loan payments, campers or boats.", transport_other = "Fuel, insurance, repairs, loan interest, leases, fares, flights.",
  health = "Premiums you pay, visits, dental, drugs, supplies.", entertainment = "Streaming, cable, events, hobbies, pets, sports, books. Also campers, boats and RVs.", clothing_care = "Clothes, shoes, laundry, haircuts.",
  education_childcare = "Tuition, supplies, student loan interest, daycare, deposits to education savings (529) accounts.", contributions = "Charity, church, child support, support for others.",
  other = "Internet, furnishings, home services, alcohol, tobacco, hotels, life insurance, fees, credit card interest.")
WLAB <- c(networth = "Net worth", assets = "All assets", debts = "All debts", a_home = "Home", a_vehicles = "Vehicles", a_bank = "Bank accounts", a_retirement = "Retirement accounts", a_investments = "Other investments", a_other = "Other property and assets",
  d_home = "Mortgage and home equity", d_vehicles = "Vehicle loans", d_student = "Student loans", d_cards = "Credit card balances", d_other = "Other debts")
WHELP <- c(a_home = "What your main home would sell for. $0 if you rent.", a_vehicles = "What your cars, trucks, campers and boats would sell for.", a_bank = "Checking, savings, money market accounts and CDs.", a_retirement = "401(k), 403(b), IRA and similar balances. Not traditional pensions or Social Security.",
  a_investments = "Stocks, bonds, mutual funds, trusts, annuities and cash value of life insurance, outside retirement accounts.", a_other = "Second homes at full value; land, rental buildings and businesses after subtracting what is owed on them; valuables.",
  d_home = "What you still owe on your main home, including home equity loans.", d_vehicles = "What you still owe on cars, trucks and other vehicles.", d_student = "What you still owe.", d_cards = "Only what you carry over after the last payment, not this month's charges.", d_other = "Loans on second homes, personal loans, credit lines, buy now, pay later, loans from a retirement plan.")
usd <- function(x) ifelse(is.na(x), "", paste0(ifelse(round(x) < 0, "-", ""), "$", formatC(abs(round(x)), big.mark = ",", format = "d")))
pct <- function(x) ifelse(is.na(x), "", ifelse(x > 0 & x < 1, "under 1%", paste0(round(x), "%")))
ord <- function(p) { p <- round(p); paste0(p, if (p %% 100 %in% 11:13) "th" else switch(as.character(p %% 10), "1" = "st", "2" = "nd", "3" = "rd", "th")) }
INAME <- c(size = "size", age = "ages", home = "home type", earners = "number of earners", prices = "local prices"); WNAME <- c(age = "age", income = "income", home = "home type", size = "size")
listing <- function(v, last) if (length(v) < 2) paste(v) else paste(paste(v[-length(v)], collapse = ", "), last, v[length(v)])
among <- function(nm, on, who) { a <- nm[on]; b <- nm[!on]; if (!length(a)) sprintf("Among all U.S. %s.", who) else paste0("Among U.S. ", who, " of similar ", listing(a, "and"), if (length(b)) paste0(", with any ", listing(b, "or")), ".") }
switches <- function(pre, nm, input) div(class = "sw", lapply(names(nm), function(k) { id <- paste0(pre, k); radioButtons(id, paste0(toupper(substr(nm[[k]], 1, 1)), substring(nm[[k]], 2)), c("Similar" = "similar", "All" = "all"), selected = isolate(if (is.null(input[[id]])) "similar" else input[[id]]), inline = TRUE) }))
ui <- fluidPage(tags$head(tags$title("Compare my household"), tags$style(HTML("
 body{font:16px/1.5 system-ui,sans-serif;color:#1d2733;background:#fff;max-width:1240px;margin:auto} h1{font-size:28px;margin:22px 0 4px} h2{font-size:20px;margin:26px 0 8px}
 .note{color:#536170;font-size:14px} .help-block{font-size:13px;color:#536170;margin:-10px 0 10px} .warn{background:#fff4dc;border-left:4px solid #b97900;padding:10px 14px;margin:12px 0}
 .own{margin:22px 0} .own summary{background:#1c5d8f;color:#fff;font-size:19px;font-weight:700;padding:12px 14px;border-radius:4px;cursor:pointer;display:list-item;list-style-position:inside} .own summary:hover,.own summary:focus{background:#154a73} .own[open] summary{margin-bottom:12px}
 .sw{display:flex;flex-wrap:wrap;gap:4px 26px;margin:8px 0 6px} .sw .form-group{margin:0;width:auto} .sw .control-label{font-size:14px;margin:0} .sw .radio-inline{font-size:14px}
 .big{font-size:18px;margin:6px 0} table{font-variant-numeric:tabular-nums} td,th{padding:5px 12px 5px 0!important} .btn-primary{background:#1c5d8f;border-color:#1c5d8f}"))),
 h1("Compare my household"), p(class = "note", "Your income, spending, debts and net worth next to American households like yours. Nothing you type leaves this computer."),
 sidebarLayout(sidebarPanel(width = 4,
  numericInput("income", "Household income before taxes, per year ($)", NA, 0), selectInput("state", "State", sort(rownames(MODEL$rw))),
  selectInput("tenure", "Home", c("Rent" = "renter", "Own, with a mortgage" = "mortgage", "Own, no mortgage" = "owned")),
  fluidRow(column(6, numericInput("size", "People", 2, 1)), column(6, numericInput("kids", "Under 18", 0, 0))),
  fluidRow(column(6, numericInput("age", "Your age", 45, 18)), column(6, numericInput("earners", "Earners", 1, 0))),
  checkboxInput("urban", "Urban or suburban area", TRUE),
  fluidRow(column(6, numericInput("ey", "12 months ending: year", 2026, 2020, 2026)), column(6, numericInput("em", "Month (1-12)", 11, 1, 12))),
  h2("What you spent"), radioButtons("per", NULL, c("Yearly amounts" = 1, "Monthly amounts" = 12), inline = TRUE), p(class = "note", "Leave blank anything you don't know. Blank is not zero."),
  uiOutput("filled"), lapply(CATS, function(k) tagList(numericInput(k, LAB[[k]], NA, 0), span(class = "help-block", HELP[[k]]))),
  tags$details(class = "own", tags$summary("What you own and owe (optional)"), p(class = "note", "Balances today, not monthly or yearly amounts. Leave blank anything you don't know; enter 0 for none. Net worth needs every box."),
   lapply(OWN, function(k) tagList(if (k == "a_home") h4("Own"), if (k == "d_home") h4("Owe"), numericInput(k, WLAB[[k]], NA, 0), span(class = "help-block", WHELP[[k]]))), actionButton("zeros", "Set blank boxes here to 0")),
  checkboxInput("gh", "Compare only with households paying about what I pay for housing", FALSE), actionButton("go", "Compare", class = "btn-primary"), checkboxInput("save", "Save my entries on this computer", FALSE), uiOutput("saved")),
 mainPanel(width = 8, uiOutput("res")))) 
server <- function(input, output, session) {
 KEYS <- c("income", "state", "tenure", "size", "kids", "age", "earners", "urban", "ey", "em", "per", CATS, OWN); opened <- Sys.time()
 kept <- if (file.exists(ENTRY)) tryCatch(readRDS(ENTRY), error = function(e) NULL)
 if (!is.null(kept)) { e <- kept$entries; for (k in intersect(KEYS, names(e))) if (k == "per") updateRadioButtons(session, k, selected = e[[k]]) else if (k == "urban") updateCheckboxInput(session, k, value = e[[k]]) else if (k %in% c("state", "tenure")) updateSelectInput(session, k, selected = e[[k]]) else updateNumericInput(session, k, value = e[[k]])
  updateCheckboxInput(session, "save", value = TRUE) }
 filled <- reactiveVal(kept$filled) # amounts copied from an example budget, and what they replaced
 # While the box is ticked, every change is saved about a second later, whether or not Compare is pressed.
 saved <- reactiveVal(if (!is.null(kept)) list(ok = TRUE, at = file.mtime(ENTRY), restored = TRUE))
 now_in <- debounce(reactive(list(entries = setNames(lapply(KEYS, function(k) input[[k]]), KEYS), filled = filled())), 1000)
 observe({ v <- now_in(); if (!isTRUE(input$save)) return()
  if (!is.null(kept) && difftime(Sys.time(), opened, units = "secs") < 3) return(invalidateLater(3000)) # let the restored values arrive first
  ok <- tryCatch({ t <- tempfile(tmpdir = dirname(ENTRY)); saveRDS(v, t); Sys.chmod(t, "600"); file.rename(t, ENTRY) }, error = function(e) FALSE, warning = function(w) FALSE)
  saved(list(ok = ok, at = Sys.time(), restored = FALSE)) })
 observeEvent(input$forget, { unlink(ENTRY); updateCheckboxInput(session, "save", value = FALSE); saved(list(ok = NA)) })
 output$saved <- renderUI({ v <- saved(); if (is.null(v)) return(p(class = "note", "Not saved. Tick the box to save now and after every change."))
  if (is.na(v$ok)) return(p(class = "note", "Saved entries deleted. What is on the page stays until you reload.")); if (!v$ok) return(div(class = "warn", "Could not save your entries."))
  at <- format(v$at, "%b %e, %l:%M:%S %p"); tagList(p(class = "note", if (isTRUE(v$restored)) paste("Restored your entries saved", at) else if (isTRUE(input$save)) paste("Saved", at) else paste("Saving is off. Your last save is kept:", at)), actionButton("forget", "Delete saved entries")) })
 disp <- reactiveVal(NULL); before <- reactiveVal(NULL) # what the chart shows between Compare presses
 cur <- reactive(if (is.null(disp())) ans() else disp())
 observeEvent(input$go, { disp(NULL); before(NULL) }, priority = 10)
 with_budget <- function(a, y, rk) { # y: yearly dollars by category, all copied from an example budget
  a$spending$yours <- unname(c(y, sum(y), sum(y[CATS != "vehicles"]))); a$shares$yours <- unname(100 * y / sum(y))
  a$spending$percentile <- rk$percentile[1:14]; a$spending$se <- rk$se[1:14]; a$shares$percentile <- rk$percentile[15:26]; a$shares$se <- rk$se[15:26]; a$examples <- CATS; a }
 without_examples <- function(a) { i <- a$spending$item %in% c(a$examples, if (length(a$examples)) c("total", "total_ex_vehicles"))
  a$spending$yours[i] <- NA_real_; a$spending$percentile[i] <- NA_real_
  if (length(a$examples)) { a$shares$yours <- NA_real_; a$shares$percentile <- NA_real_ }; a$examples <- character(); a }
 is_example <- function(k) { f <- filled(); !is.null(f) && identical(f$per, input$per) && isTRUE(input[[k]] == f$new[[k]]) }
 put <- function(v) for (k in CATS) updateNumericInput(session, k, value = v[[k]])
 lapply(1:3, function(j) observeEvent(input[[paste0("fill", j)]], {
  now <- cur(); y <- as_entered(now$baskets[j, ], as.numeric(input$per)); new <- as.list(y / ifelse(CATS == "vehicles", 1, as.numeric(input$per)))
  old <- if (is.null(filled())) setNames(lapply(CATS, function(k) input[[k]]), CATS) else filled()$old
  oper <- if (is.null(filled())) input$per else filled()$oper
  filled(list(new = new, old = old, per = input$per, oper = oper, name = c("lower", "middle", "higher")[j]))
  if (is.null(disp())) before(now); disp(with_budget(now, y, now$example_ranks[[input$per]][[j]])); put(new) }))
 observeEvent(input$undo, { f <- filled(); if (!is.null(f)) { put(f$old); updateRadioButtons(session, "per", selected = f$oper); filled(NULL)
  disp(without_examples(if (is.null(before())) ans() else before())); before(NULL) } })
 output$filled <- renderUI({ f <- filled(); if (!is.null(f)) div(class = "warn", sprintf("Filled with the %s example budget. Replace each amount with your own, then press Compare. Amounts you leave unchanged show as hollow dots, and their percentiles carry an asterisk.", f$name), br(), actionButton("undo", "Undo and restore what I had")) })
 ans <- eventReactive(input$go, { validate(need(!is.na(input$income), "Enter your household income."), need(isTRUE(input$size > input$kids), "People must be more than the number under 18."), need(isTRUE(input$em %in% 1:12), "Month must be 1 to 12."))
  sp <- setNames(lapply(CATS, function(k) input[[k]] * if (k == "vehicles") 1 else as.numeric(input$per)), CATS)
  ex <- CATS[vapply(CATS, is_example, TRUE)]
  h <- list(income = input$income, size = input$size, kids = input$kids, age = input$age, earners = input$earners, tenure = input$tenure, state = input$state, urban = input$urban, end_year = input$ey, end_month = input$em)
  withProgress(message = "Comparing", tryCatch(c(answer(h, sp, MODEL, CPI, given_housing = isTRUE(input$gh), phone = PHONE), list(examples = ex, h = h)), error = function(e) validate(need(FALSE, conditionMessage(e))))) })
 output$res <- renderUI({ if (!input$go) return(tagList(h2("Fill in the left side and press Compare"), p("Only income and the household details are required. You will see the usual range for each kind of spending even if you leave the amounts blank.")))
  a <- ans(); r <- a$spending
  tagList(if (a$weak) div(class = "warn", strong("Weak comparison. "), sprintf("Few surveyed households resemble yours (about %d after weighting), so percentiles are hidden and the ranges are rough.", round(a$n_eff))),
   h2("Income"), p(class = "note", "Compare with households that are similar to yours, or with all of them, on each trait."), switches("i_", INAME, input), uiOutput("inc"),
   h2(if (a$given_housing) "Spending, among similar households paying about your housing cost" else "Spending"), radioButtons("unit", "Show spending and budgets as", c("Dollars" = "usd", "Percent of total spending" = "pct"), selected = isolate(if (is.null(input$unit)) "usd" else input$unit), inline = TRUE), uiOutput("key"),
   plotOutput("plot", height = "520px"), tableOutput("tab"),
   h2("Three whole budgets from households like yours"), p(class = "note", "Simulated yearly budgets near the lower quarter, middle and upper quarter of total spending. They add up, unlike a list of averages."), uiOutput("bask"), p(class = "note", "The buttons copy a budget into What you spent, as a starting point to edit. These are examples of what similar households spend, not targets."),
   h2("Net worth and debt"), p(class = "note", "Compare with families that are similar to yours, or with all of them, on each trait."), switches("w_", WNAME, input), uiOutput("wealth"),
   h2("Read this with care"), tags$ul(tags$li(sprintf("About %d similar households in the 2022-2024 survey support this comparison, after weighting.", round(a$n_eff))),
    tags$li("Local prices are state averages. A costly city and a cheap rural area in one state look the same here."),
    tags$li("Survey households forget some spending. If you track every dollar, you may look like a higher spender than you are."),
    tags$li("Dollars are for your own 12 months. Loan principal, income taxes and retirement saving are not in the total."),
    tags$li("Income taxes are left out because the survey stopped including them in 2024, and its earlier figures were estimates, not what households reported. Property tax is inside the housing payment, and sales tax is inside each purchase."),
    tags$li("A percentile shows what similar households do, not what is affordable or wise."))) })
 picked <- function(pre, nm) { v <- vapply(names(nm), function(k) { x <- input[[paste0(pre, k)]]; is.null(x) || x == "similar" }, TRUE); v }
 ion <- debounce(reactive(picked("i_", INAME)), 500); won <- debounce(reactive(picked("w_", WNAME)), 500)
 output$inc <- renderUI({ a <- ans(); on <- ion(); i <- if (all(on)) a$income else answer_income(a$h, MODEL, CPI, PHONE, names(on)[on])
  tagList(p(class = "big", if (is.na(i$percentile)) "Too few similar households to rank your income. Try switching a trait to All." else if (i$percentile > 99) "Your income is above the 99th percentile." else if (i$percentile < 1) "Your income is below the 1st percentile." else sprintf("Your income is at the %s percentile (give or take %d).", ord(i$percentile), max(1, round(2 * i$se)))),
   p(class = "note", sprintf("%s The middle one has %s; the middle half have %s to %s.", among(INAME, on, "households"), usd(i$p50), usd(i$p25), usd(i$p75)))) })
 observeEvent(input$zeros, for (k in OWN) if (is.na(input[[k]])) updateNumericInput(session, k, value = 0))
 went <- eventReactive(input$go, { h <- list(income = input$income, size = input$size, age = input$age, tenure = input$tenure, end_year = input$ey, end_month = input$em); tot <- ans()$spending; tot <- if (length(ans()$examples)) NA_real_ else tot$yours[tot$item == "total"]
  pos <- function(k) isTRUE(input[[k]] > 0); note <- if (input$tenure == "renter" && (pos("a_home") || pos("d_home"))) "You chose Rent but entered a home value or mortgage. Change Home on the left if you own your home." else if (input$tenure == "owned" && pos("d_home")) "You chose Own, no mortgage but entered a mortgage. Change Home on the left." else if (input$tenure == "mortgage" && isTRUE(input$d_home == 0)) "You chose Own, with a mortgage but entered $0 owed on it. Change Home on the left if it is paid off."
  list(h = h, own = setNames(lapply(OWN, function(k) input[[k]]), OWN), tot = tot, note = note) })
 wealth <- reactive({ e <- went(); on <- won(); o <- tryCatch(answer_wealth(e$h, e$own, WEALTH, CPI, spending = e$tot, similar = names(on)[on]), error = function(e) validate(need(FALSE, conditionMessage(e)))); o$note <- e$note; o$on <- on; o })
 output$wealth <- renderUI({ a <- wealth(); r <- a$ratio; nw <- a$table[1, ]
  tagList(if (!is.null(a$note)) div(class = "warn", a$note), if (a$weak) div(class = "warn", strong("Weak comparison. "), "Too few families in the wealth survey resemble yours, so percentiles are hidden and the ranges are rough. Try switching a trait to All."),
   if (!is.na(nw$percentile)) p(class = "big", if (nw$percentile > 99) "Your net worth is above the 99th percentile." else if (nw$percentile < 1) "Your net worth is below the 1st percentile." else sprintf("Your net worth is at the %s percentile (give or take %d).", ord(nw$percentile), max(1, round(2 * nw$se)))),
   p(class = "note", among(WNAME, a$on, "families"), " Bar: the middle half. Line: 10th to 90th percentile. Tick: the middle family. Dot: you. Equal steps multiply dollars; amounts below zero mean owing more than is owned."),
   plotOutput("wplot", height = "520px"), tableOutput("wtab"),
   if (!is.na(r$yours)) p(sprintf("Your debts are %s%% of your yearly income%s. The middle family's are %s%%; the middle half run from %s%% to %s%%.", format(round(r$yours), big.mark = ","), if (is.na(r$percentile)) "" else sprintf(", higher than about %d%% of these families (give or take %d)", round(r$percentile), max(1, round(2 * r$se))), round(r$p50), round(r$p25), round(r$p75))),
   if (!is.na(a$months)) p(sprintf("Your bank accounts would cover about %s months of the spending you entered.", format(round(a$months, 1), big.mark = ","))),
   tags$ul(class = "note", tags$li(sprintf("From %s families in the Federal Reserve's 2025 Survey of Consumer Finances. These are not the households in the spending comparison.", format(a$families, big.mark = ","))),
    tags$li("The survey file has no location, so an expensive area is compared with the whole country. This matters most for home value and mortgage."),
    tags$li("Dollars are adjusted for general inflation since 2025, not for changes in house or stock prices."),
    tags$li("Traditional pensions and future Social Security are not counted. Percentiles are least reliable for low incomes."))) })
 wsc <- function(v) asinh(v / 1000)
 output$wplot <- renderPlot({ r <- wealth()$table; r$lab <- factor(WLAB[r$item], rev(WLAB[W_ALL])); r$zero <- r$p75 == 0 & r$p25 == 0 & (is.na(r$yours) | r$yours == 0); d <- r[!r$zero, ]; b <- c(-1e5, -1e4, -1e3, 0, 1e3, 1e4, 1e5, 1e6, 1e7)
  p <- ggplot(d, aes(y = lab)) + geom_linerange(aes(xmin = wsc(p10), xmax = wsc(p90)), color = "#8fa3b5", linewidth = .8) + geom_linerange(aes(xmin = wsc(p25), xmax = wsc(p75)), color = "#9cc3de", linewidth = 6) + geom_point(aes(x = wsc(p50)), shape = 124, size = 6, color = "#1c5d8f") +
   scale_y_discrete(limits = levels(r$lab)) + scale_x_continuous(breaks = wsc(b), labels = c("-$100k", "-$10k", "-$1k", "$0", "$1k", "$10k", "$100k", "$1M", "$10M"), minor_breaks = NULL) + labs(x = NULL, y = NULL) + theme_minimal(base_size = 15) + theme(panel.grid.major.y = element_blank(), axis.text = element_text(color = "#1d2733"))
  if (any(r$zero)) p <- p + geom_text(data = r[r$zero, ], aes(x = .35, label = sprintf("%d%% of these families had none", round(100 - any))), hjust = 0, color = "#536170", size = 4.4)
  y <- r[!is.na(r$yours), ]; if (nrow(y)) p <- p + geom_point(data = y, aes(x = wsc(yours)), size = 4.5, color = "#c2410c"); p }, res = 96)
 output$wtab <- renderTable({ r <- wealth()$table
  rank <- ifelse(is.na(r$percentile), "", ifelse(r$yours == 0 & r$any < 99.5 & r$item != "networth", sprintf("none, like %d%%", round(100 - r$any)), sprintf("%s (±%d)", ifelse(r$percentile > 99, "above 99", ifelse(r$percentile < 1, "below 1", round(r$percentile))), pmax(1, round(2 * r$se)))))
  data.frame(` ` = WLAB[r$item], You = usd(r$yours), `Middle half` = paste(usd(r$p25), "to", usd(r$p75)), Middle = usd(r$p50), `Have any` = ifelse(r$item == "networth", "", paste0(round(r$any), "%")), `Your percentile` = rank, check.names = FALSE) }, align = "lrrrrr")
 output$key <- renderUI(p(class = "note", "Bar: the middle half of households like yours. Line: 10th to 90th percentile. Tick: the middle household. Dot: you.", if (length(cur()$examples)) "Hollow dot: an amount from the example budget.", if (identical(input$unit, "pct"))
   paste("Percentages are of each household's own total, so the middle values do not add to 100.", if (anyNA(cur()$shares$yours)) "Your own percentages appear once every category is filled in.") else "Each step on the scale multiplies dollars."))
 view <- reactive({ a <- cur(); p <- identical(input$unit, "pct"); r <- if (p) a$shares else a$spending; r$example <- r$item %in% a$examples | (length(a$examples) == 12 & r$item %in% c("total", "total_ex_vehicles")); r$partly <- length(a$examples) > 0 & (p | r$item %in% c("total", "total_ex_vehicles")); list(r = r, p = p, f = if (p) pct else usd) })
 output$plot <- renderPlot({ v <- view(); r <- v$r; r$lab <- factor(LAB[r$item], rev(LAB[r$item])); lo <- if (v$p) 0 else 100; f <- function(x) pmax(x, lo); r$zero <- r$p75 <= 0 & (is.na(r$yours) | r$yours <= 0) # text only where no dot would cover it
  d <- r[!r$zero, ]; p <- ggplot(d, aes(y = lab)) + geom_linerange(aes(xmin = f(p10), xmax = f(p90)), color = "#8fa3b5", linewidth = .8) + geom_linerange(aes(xmin = f(p25), xmax = f(p75)), color = "#9cc3de", linewidth = 6) +
   geom_point(aes(x = f(p50)), shape = 124, size = 6, color = "#1c5d8f") + scale_y_discrete(limits = levels(r$lab)) +
   (if (v$p) scale_x_continuous(labels = function(x) paste0(x, "%"), limits = c(0, NA)) else scale_x_log10(breaks = c(100, 300, 1000, 3000, 10000, 30000, 100000, 300000), labels = function(x) ifelse(x <= lo, "$100 or less", usd(x)))) +
   labs(x = NULL, y = NULL) + theme_minimal(base_size = 15) + theme(panel.grid.major.y = element_blank(), panel.grid.minor = element_blank(), axis.text = element_text(color = "#1d2733"))
  if (any(r$zero)) p <- p + geom_text(data = r[r$zero, ], aes(x = if (v$p) 1.5 else lo * 1.25, label = sprintf("%d%% of similar households had none", round(100 - any))), hjust = 0, color = "#536170", size = 4.4)
  y <- r[!is.na(r$yours) & !r$example, ]; if (nrow(y)) p <- p + geom_point(data = y, aes(x = f(yours)), size = 4.5, color = "#c2410c")
  z <- r[!is.na(r$yours) & r$example, ]; if (nrow(z)) p <- p + geom_point(data = z, aes(x = f(yours)), shape = 21, size = 4, stroke = 1.6, fill = "white", color = "#c2410c")
  p }, res = 96)
 output$tab <- renderTable({ v <- view(); r <- v$r
  rank <- ifelse(is.na(r$percentile), "", ifelse(r$yours == 0, sprintf("none, like %d%%", round(100 - r$any)), sprintf("%s (±%d)", ifelse(r$percentile > 99, "above 99", ifelse(r$percentile < 1, "below 1", round(r$percentile))), pmax(1, round(2 * r$se)))))
  rank <- ifelse((r$example | r$partly) & rank != "", paste(rank, "*"), rank)
  o <- data.frame(` ` = LAB[r$item], You = v$f(r$yours), `Middle half` = paste(v$f(r$p25), "to", v$f(r$p75)), Middle = v$f(r$p50), `Your percentile` = rank, check.names = FALSE)
  names(o)[2] <- if (v$p) "You, share of total" else "You, per year"; if (any(grepl("\\*$", rank))) names(o)[5] <- "Your percentile (* uses example amounts)"; o }, align = "lrrrr")
 output$bask <- renderUI({ b <- cur()$baskets; p <- identical(input$unit, "pct"); B <- if (p) 100 * b / b[, "total"] else b; f <- if (p) pct else usd
  tags$table(class = "table", tags$thead(tags$tr(tags$th(), lapply(c("Lower", "Middle", "Higher"), function(x) tags$th(style = "text-align:right", x)))),
   tags$tbody(lapply(colnames(b), function(k) tags$tr(tags$td(LAB[[k]]), lapply(1:3, function(j) tags$td(style = "text-align:right", f(B[j, k]))))),
    if (p) tags$tr(tags$td("Total in dollars"), lapply(1:3, function(j) tags$td(style = "text-align:right", usd(b[j, "total"])))),
    tags$tr(tags$td(), lapply(1:3, function(j) tags$td(style = "text-align:right", actionButton(paste0("fill", j), c("Use lower", "Use middle", "Use higher")[j])))))) })
}
shinyApp(ui, server)
